import os
from pathlib import Path
import shlex
import shutil
import signal
import struct
import subprocess
import tempfile
import textwrap
import time
import unittest
import zipfile

script = Path(__file__).resolve().parents[1] / 'scripts/quest-install.sh'

# Pushes are closed to the game as a Quest 3's shell makes them; no `am`, so a restore that starts the game fails.
# FAKE_FAIL names the adb call that fails, or with `corrupt` a push that lands other bytes; FAKE_REFUSE=N refuses the
# first N pushes as a freshly installed app's folder does; FAKE_UPDATE is what `install -r` over an installed build
# prints, refused unless it is Success. FAKE_HANG is the text of the adb call that never returns, or
# with `once erased` a clear or uninstall that erases and never returns.
FAKE_ADB = textwrap.dedent('''\
    #!/usr/bin/env python3
    import os, shlex, shutil, subprocess, sys, time
    root = os.environ['FAKE_QUEST']
    files_of = lambda pkg: root + '/sdcard/Android/data/' + pkg + '/files'
    on_device = lambda path: root + path
    args = sys.argv[1:]
    fail = os.environ.get('FAKE_FAIL', '')
    with open(root + '/adb.log', 'a') as log:
        log.write(' '.join(args) + '\\n')
    def hang():
        open(root + '/hung', 'w').close()
        time.sleep(600)
    if os.environ.get('FAKE_HANG', '\\n') in ' '.join(args):
        hang()
    if args[0] == 'install':
        update = os.environ['FAKE_UPDATE']
        if '-r' in args and os.path.exists(root + '/installed') and update != 'Success':
            print(update)
            sys.exit(1)
        open(root + '/installed', 'w').close()
    elif args[0] == 'uninstall':
        os.remove(root + '/installed')
        shutil.rmtree(files_of(args[1]), ignore_errors=True)
        if os.environ.get('FAKE_HANG') == 'once erased':
            hang()
    elif args[0] == 'pull':
        if fail == 'pull':
            sys.exit(1)
        shutil.copytree(on_device(args[1]), args[2], dirs_exist_ok=True)
    elif args[0] == 'push':
        if fail == 'stage' and args[2].endswith('/bench.json'):
            sys.exit(43)
        refused = root + '/refused-pushes'
        if fail == 'push' or (os.path.getsize(refused) if os.path.exists(refused) else 0) < int(os.environ.get('FAKE_REFUSE', 0)):
            with open(refused, 'a') as f:
                f.write('x')
            sys.exit('adb: error: failed to copy: remote secure_mkdirs failed: Operation not permitted')
        source, target = args[1], on_device(args[2])
        if target.endswith('/'):
            target += os.path.basename(source)
        os.makedirs(os.path.dirname(target), exist_ok=True)
        if os.path.isdir(source):
            for at, folders, names in os.walk(source):
                for name in names:
                    to = os.path.join(target, os.path.relpath(os.path.join(at, name), source))
                    os.makedirs(os.path.dirname(to), exist_ok=True)
                    shutil.copy(os.path.join(at, name), to)
            for at, folders, names in os.walk(target):
                os.chmod(at, 0o2770)
                for name in names:
                    os.chmod(os.path.join(at, name), 0o640)
        else:
            shutil.copy(source, target)
            os.chmod(target, 0o640)
        if fail == 'corrupt':
            for at, folders, names in os.walk(target) if os.path.isdir(target) else [('', [], [target])]:
                for name in names:
                    with open(os.path.join(at, name), 'ab') as f:
                        f.write(b'!')
    elif args[0] == 'shell' and (fail == 'shell' or fail == 'shell-after-uninstall' and 'uninstall' in open(root + '/adb.log').read()):
        sys.exit('error: closed')
    elif args[:3] == ['shell', 'pm', 'clear']:
        shutil.rmtree(files_of(args[3]))
        if os.environ.get('FAKE_HANG') == 'once erased':
            hang()
        if fail == 'clear':
            sys.exit(42)
    elif args[:3] == ['shell', 'dumpsys', 'package']:
        print('versionName=' + os.environ['FAKE_VERSION'])
    elif args[0] == 'shell' and args[1].startswith('setprop '):
        _, name, value = shlex.split(args[1])
        with open(root + '/' + name, 'w') as prop:
            prop.write(value)
    elif args[:2] == ['shell', 'getprop']:
        if os.path.exists(root + '/' + args[2]):
            print(open(root + '/' + args[2]).read())
    elif args[0] == 'shell' and (args[1].startswith('logcat ') or
                                 args[1:3] in (['am', 'broadcast'], ['am', 'force-stop'])):
        pass
    elif args[0] == 'shell':
        sys.exit(subprocess.run(['sh', '-c', ' '.join(args[1:]).replace('/sdcard', root + '/sdcard').replace('/data/local/tmp', root + '/data/local/tmp')]).returncode)
    else:
        sys.exit('fake adb: ' + ' '.join(args))
    ''')


def apk(path, package, quest=True, version="1"):
    strings = ['manifest', 'package', package, 'versionName', version] + ['com.oculus.intent.category.VR'] * quest
    offsets, data = [], b''
    for t in strings:
        offsets.append(len(data))
        data += struct.pack('<H', len(t)) + t.encode('utf-16le') + b'\0\0'
    data += b'\0' * (-len(data) % 4)
    start = 28 + 4 * len(strings)
    pool = struct.pack('<HHIIIIII', 0x0001, 28, start + len(data), len(strings), 0, 0, start, 0)
    pool += b''.join(struct.pack('<I', o) for o in offsets) + data
    attr = struct.pack('<IIIHBBI', 0xFFFFFFFF, 1, 2, 8, 0, 0x03, 2)
    attr += struct.pack('<IIIHBBI', 0xFFFFFFFF, 3, 0xFFFFFFFF, 8, 0, 0x03, 4)
    tag = struct.pack('<IIIIHHHHHH', 0, 0xFFFFFFFF, 0xFFFFFFFF, 0, 20, 20, 2, 0, 0, 0) + attr
    tag = struct.pack('<HHI', 0x0102, 16, 8 + len(tag)) + tag
    body = pool + tag
    with zipfile.ZipFile(path, 'w') as z:
        z.writestr('AndroidManifest.xml', struct.pack('<HHI', 0x0003, 8, 8 + len(body)) + body)
    return path


class QuestInstallKeepsSaves(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        bin = self.root / 'bin'
        bin.mkdir()
        (bin / 'adb').write_text(FAKE_ADB)
        (bin / 'adb').chmod(0o755)
        (bin / 'sleep').write_text(f'#!/bin/sh\necho >> {self.root}/sleeps\n')
        (bin / 'sleep').chmod(0o755)
        self.quest = self.root / 'quest'
        self.files = self.quest / 'sdcard/Android/data/io.github.bddapbot.cairnfold/files'
        (self.files / 'avatars').mkdir(parents=True)
        self.game_made = {self.files / 'avatars'}
        (self.files / 'bench').mkdir()
        (self.files / 'gardens').mkdir()
        self.game_made.add(self.files / 'gardens')
        (self.files / 'gardens/1.save').write_bytes(b'the players\x00 garden')
        (self.files / 'gardens/1.save.bad').write_bytes(b'an unreadable garden')
        (self.files / 'avatars/Wren.vrm').write_bytes(b'vrm')
        (self.files / 'bench/metrics.json').write_text('{}')
        (self.files / 'check/bench').mkdir(parents=True)
        (self.files / 'check/bench/drive.sh').write_text('true')
        (self.files / 'launch.args').write_text('--bench')
        (self.quest / 'data/local/tmp').mkdir(parents=True)
        (self.quest / 'installed').touch()
        self.saves = self.root / 'saves'
        self.env = dict(os.environ, PATH=f'{bin}:{os.environ["PATH"]}', FAKE_QUEST=str(self.quest),
                        CAIRNFOLD_QUEST_SAVES=str(self.saves))

    def tearDown(self):
        self.temporary.cleanup()

    def install(self, package='io.github.bddapbot.cairnfold', quest=True, **env):
        path = apk(self.root / 'old.apk', package, quest)
        env = {'FAKE_UPDATE': 'Failure [INSTALL_FAILED_VERSION_DOWNGRADE]', **env}
        return subprocess.run([str(script), str(path)], env=dict(self.env, **env), capture_output=True, text=True)

    def cold_bench(self):
        scripts = self.root / 'scripts'
        scripts.mkdir()
        for name in ('bench.sh', 'records.sh', 'quest-install.sh'):
            shutil.copy(script.with_name(name), scripts)
        scene = self.root / 'demo/stress.json'
        scene.parent.mkdir()
        scene.write_text('[]')

        def git(*args):
            return subprocess.check_output(['git', *args], cwd=self.root, text=True).strip()

        git('init', '-q')
        git('add', 'scripts', 'demo')
        git('-c', 'user.name=Test', '-c', 'user.email=test@example.org', 'commit', '-qm', 'fixture')
        version = git('rev-parse', '--short', 'HEAD')
        apk(self.root / 'bench.apk', self.files.parent.name, version=version)
        env = {k: v for k, v in self.env.items() if not k.startswith('CAIRNFOLD_') or k == 'CAIRNFOLD_QUEST_SAVES'}
        env.update(CAIRNFOLD_COLD='1', FAKE_VERSION=version, FAKE_UPDATE='Success')
        scene.write_text('[{}]')
        git('-c', 'user.name=Test', '-c', 'user.email=test@example.org', 'commit', '-qam', 'different scene')
        return scene, [scripts / 'bench.sh'], env

    def killed(self, command, sent, **env):
        """Runs `command` until the adb call FAKE_HANG names, then kills its whole process group."""
        run = subprocess.Popen(command, env=dict(self.env, **env), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        until = time.monotonic() + 60
        while not (self.quest / 'hung').exists():
            self.assertLess(time.monotonic(), until, 'the adb call never came')
            self.assertIsNone(run.poll(), 'it ended before the adb call')
            time.sleep(0.01)
        os.killpg(run.pid, sent)
        run.wait(timeout=60)
        (self.quest / 'hung').unlink()

    def held(self):
        return {str(p.relative_to(self.files)): p.read_bytes() for p in self.files.rglob('*')
                if p.is_file() and p.relative_to(self.files).parts[0] in ('avatars', 'gardens')}

    def test_the_next_run_puts_back_the_saves_a_killed_one_left_off(self):
        scene, bench, env = self.cold_bench()
        scene.write_text('[]')
        path = str(self.root / 'bench.apk')
        saves = self.held()
        self.assertIn('avatars/Wren.vrm', saves)
        cold = [*bench, self.root / 'out', '--android', path]
        downgrade = dict(env, FAKE_UPDATE='Failure [INSTALL_FAILED_VERSION_DOWNGRADE]')
        kills = {'a cold bench': (cold, dict(env, FAKE_HANG='/bench.json')),
                 'a cold bench clearing': (cold, dict(env, FAKE_HANG='once erased')),
                 'an uninstalling install': ([script, path], dict(downgrade, FAKE_HANG='once erased'))}
        backup = [script, '--backup', self.root / 'copy', path]
        for killed, (command, how) in kills.items():
            with self.subTest(killed=killed):
                self.killed(command, signal.SIGKILL, **how)
                self.assertEqual(self.held(), {})
                following = backup if killed == 'a cold bench' else [script, path]
                run = subprocess.run(following, env=env, capture_output=True, text=True)
                self.assertEqual(run.returncode, 0, run.stderr)
                self.assertEqual(self.held(), saves)
                self.assertEqual(list((self.quest / 'data/local/tmp').iterdir()), [])
        self.assertEqual((self.root / 'copy/avatars/Wren.vrm').read_bytes(), b'vrm')

    def owe(self, garden=b'owed'):
        owed = self.root / 'owed'
        (owed / 'gardens').mkdir(parents=True)
        (owed / 'gardens/1.save').write_bytes(garden)
        note = self.quest / 'data/local/tmp/quest-owed-io.github.bddapbot.cairnfold'
        note.write_text(f'{owed}\n')
        return owed, note

    def run_script(self, *args, **env):
        return subprocess.run([script, *args], env=dict(self.env, **env), capture_output=True, text=True)

    def test_every_step_puts_back_owed_saves_and_copies_off_what_they_go_over(self):
        path = apk(self.root / 'old.apk', self.files.parent.name)
        other = self.root / 'other/avatars/Moth.vrm'
        other.parent.mkdir(parents=True)
        other.write_bytes(b'moth')
        steps = {'update': ([path], 'Success'), 'refused': ([path], 'Failure [INSTALL_FAILED_INSUFFICIENT_STORAGE]'), 'downgrade': ([path], 'Failure [INSTALL_FAILED_VERSION_DOWNGRADE]'),
                 'clear': (['--clear', path], ''), 'settle': (['--settle', path], ''),
                 'backup': (['--backup', self.root / 'copy', path], ''), 'restore': (['--restore', self.root / 'other', path], '')}
        for step, (args, update) in steps.items():
            with self.subTest(step=step):
                shutil.rmtree(self.root / 'owed', ignore_errors=True)
                shutil.rmtree(self.saves, ignore_errors=True)
                (self.files / 'gardens').mkdir(parents=True, exist_ok=True)
                (self.files / 'gardens/1.save').write_bytes(b'since')
                note = self.owe()[1]
                run = self.run_script(*args, FAKE_UPDATE=update)
                self.assertEqual(run.returncode, int(step == 'refused'), run.stderr)
                self.assertIn('am force-stop', (self.quest / 'adb.log').read_text())
                (self.quest / 'adb.log').unlink()
                copies = {p.read_bytes(): p for p in self.saves.glob('*/gardens/1.save')}
                self.assertIn(str(copies[b'since'].parents[1]), run.stderr)
                if step == 'clear':
                    self.assertEqual(note.read_text(), f"{copies[b'owed'].parents[1]}\n")
                else:
                    self.assertEqual((self.files / 'gardens/1.save').read_bytes(), b'owed')
                    self.assertFalse(note.exists())
        self.assertEqual((self.root / 'copy/gardens/1.save').read_bytes(), b'owed')
        self.assertEqual((self.files / 'avatars/Moth.vrm').read_bytes(), b'moth')

    def test_a_run_killed_before_it_erased_anything_owes_nothing(self):
        path = apk(self.root / 'old.apk', self.files.parent.name)
        self.killed([script, '--clear', path], signal.SIGKILL, FAKE_HANG='pm clear')
        (self.files / 'gardens/1.save').write_bytes(b'a garden since')
        run = self.install(FAKE_UPDATE='Success')
        self.assertEqual(run.returncode, 0, run.stderr)
        self.assertEqual((self.files / 'gardens/1.save').read_bytes(), b'a garden since')
        self.assertEqual(list((self.quest / 'data/local/tmp').iterdir()), [])

    def test_a_debt_that_cannot_be_read_or_paid_stops_the_next_clear(self):
        path = apk(self.root / 'old.apk', self.files.parent.name)
        owed, note = self.owe()
        run = self.run_script('--clear', path, FAKE_FAIL='shell')
        self.assertIn('could not tell', run.stderr)
        shutil.rmtree(owed)
        gone = self.run_script('--clear', path)
        self.assertIn(str(owed), gone.stderr)
        self.assertIn(f'adb shell rm /data/local/tmp/{note.name}', gone.stderr)
        for run in run, gone:
            self.assertNotEqual(run.returncode, 0)
        self.assertNotIn('pm clear', (self.quest / 'adb.log').read_text())
        self.assertTrue(note.exists())

    def test_cold_bench_checks_before_clear_and_restores_the_saves_and_default_props_once_it_clears(self):
        scene, bench, env = self.cold_bench()
        for failure in ('tree', 'clear', 'stage', 'wake'):
            with self.subTest(failure=failure):
                env['FAKE_FAIL'] = failure
                (self.files / 'gardens').mkdir(parents=True, exist_ok=True)
                (self.files / 'gardens/1.save').write_bytes(b'the players\x00 garden')
                scene.write_text('[{}]' if failure == 'tree' else '[]')
                log = self.quest / 'adb.log'
                log.write_text('')
                leaked = {'guardian_pause': '1', 'cpuLevel': '4', 'gpuLevel': '4'}
                for name, value in leaked.items():
                    (self.quest / f'debug.oculus.{name}').write_text(value)
                run = subprocess.run([*bench, self.root / failure, '--android', self.root / 'bench.apk'],
                                     env=env, capture_output=True, text=True, timeout=600)
                if failure == 'tree':
                    self.assertEqual(run.returncode, 1, run.stderr)
                    self.assertIn('records: this checkout', run.stderr)
                    self.assertNotIn('install -r', log.read_text())
                    self.assertNotIn('pm clear', log.read_text())
                else:
                    self.assertEqual(run.returncode, {'clear': 42, 'stage': 43, 'wake': 1}[failure], run.stderr)
                    self.assertIn('pm clear', log.read_text())
                    self.assertEqual({name: (self.quest / f'debug.oculus.{name}').read_text() for name in leaked},
                                     {'guardian_pause': '0', 'cpuLevel': '', 'gpuLevel': ''})
                if failure == 'wake':
                    self.assertIn('the headset did not wake', run.stderr)
                    self.assertIn("setprop debug.oculus.guardian_pause '1'", log.read_text())
                self.assertEqual((self.files / 'gardens/1.save').read_bytes(), b'the players\x00 garden')

    def test_an_update_adb_accepts_leaves_the_saves_where_they_are(self):
        run = self.install(FAKE_UPDATE='Success')
        self.assertEqual(run.returncode, 0, run.stderr)
        log = (self.quest / 'adb.log').read_text()
        self.assertIn('install -r', log)
        self.assertNotIn('uninstall', log)
        self.assertNotIn('pull', log)
        self.assertEqual((self.files / 'gardens/1.save').read_bytes(), b'the players\x00 garden')

    def test_an_update_signed_by_another_key_uninstalls_and_restores(self):
        run = self.install(FAKE_UPDATE='Failure [INSTALL_FAILED_UPDATE_INCOMPATIBLE: signatures do not match]')
        self.assertEqual(run.returncode, 0, run.stderr)
        log = (self.quest / 'adb.log').read_text()
        self.assertIn('uninstall', log)
        self.assertIn('install -g', log)
        self.assertEqual((self.files / 'gardens/1.save').read_bytes(), b'the players\x00 garden')

    def test_any_other_refused_update_fails_and_uninstalls_nothing(self):
        run = self.install(FAKE_UPDATE='Failure [INSTALL_FAILED_INSUFFICIENT_STORAGE]')
        self.assertNotEqual(run.returncode, 0)
        self.assertIn('INSTALL_FAILED_INSUFFICIENT_STORAGE', run.stderr)
        self.assertNotIn('uninstall', (self.quest / 'adb.log').read_text())

    def test_a_build_installed_as_another_package_never_touches_the_game(self):
        run = self.install(package='io.github.bddapbot.nestbisect')
        self.assertEqual(run.returncode, 0, run.stderr)
        log = (self.quest / 'adb.log').read_text()
        self.assertIn('uninstall io.github.bddapbot.nestbisect', log)
        self.assertNotIn('cairnfold', log)
        self.assertEqual((self.files / 'gardens/1.save').read_bytes(), b'the players\x00 garden')

    def test_an_apk_without_the_vr_category_is_refused(self):
        run = self.install(quest=False)
        self.assertNotEqual(run.returncode, 0)
        self.assertIn('no Quest APK', run.stderr)
        self.assertFalse((self.quest / 'adb.log').exists())

    def test_the_package_is_read_from_the_apk(self):
        run = subprocess.run([str(script), '--package', str(apk(self.root / 'x.apk', 'a.b.c'))], capture_output=True, text=True)
        self.assertEqual(run.stdout.strip(), 'a.b.c', run.stderr)

    def start_game(self):
        """As a Quest 3 lets the game: it reads or writes only what it made or the shell opened to all."""
        def opened(path, bit):
            return path in self.game_made or path.stat().st_mode & bit
        self.files.mkdir(parents=True, exist_ok=True)
        self.game_made.add(self.files)
        for path in self.files.rglob('*'):
            if path.is_file():
                self.assertTrue(opened(path, 0o004), f'the game cannot read {path}')
            else:
                self.assertTrue(opened(path, 0o002), f'the game cannot write into {path}')
                (path / 'new').write_bytes(b'')
        (self.files / 'gardens').mkdir(exist_ok=True)
        (self.files / 'gardens/1.save.new').write_bytes(b'a garden')
        (self.files / 'gardens/1.save.new').rename(self.files / 'gardens/1.save')
        if (self.files / 'record-sessions').exists():
            if not (self.files / 'sessions').exists():
                (self.files / 'sessions').mkdir()
            (self.files / 'sessions/9-9-9-0000.jsonl').write_text('{}')

    def test_an_install_that_uninstalls_puts_back_every_shape_of_saves(self):
        sessions = {'sessions/1-2-3-0000.jsonl': b'{}', 'sessions/1-2-3-0001.jsonl': b'{"part":2}'}
        shapes = {
            'sessions only': sessions,
            'record-sessions': {'record-sessions': b'', **sessions},
            'empty': {},
            'full': {'garden.save': b'a garden from before the shelf', 'garden.save.bad': b'its unreadable twin', 'gardens/1.save': b'the players\x00 garden', 'gardens/1.save.bad': b'an unreadable garden', 'gardens/1-1800000000.backup': b'a garden earlier',
                     'avatars/Wren.vrm': b'vrm', "avatars/a folder's/Moth.vrm": b'moth', 'record-sessions': b'', **sessions},
        }
        for shape, saves in shapes.items():
            with self.subTest(shape=shape):
                self.tearDown()
                self.setUp()
                for p in list(self.files.iterdir()):
                    if p.name not in ('bench', 'check', 'launch.args'):
                        shutil.rmtree(p) if p.is_dir() else p.unlink()
                (self.files / 'avatars/empty').mkdir(parents=True)
                for rel, data in saves.items():
                    (self.files / rel).parent.mkdir(parents=True, exist_ok=True)
                    self.game_made.add((self.files / rel).parent)
                    (self.files / rel).write_bytes(data)
                run = self.install()
                self.assertEqual(run.returncode, 0, run.stderr)
                log = (self.quest / 'adb.log').read_text()
                self.assertIn('uninstall', log)
                self.assertNotIn('am start', log)
                on_device = {str(p.relative_to(self.files)): p.read_bytes() for p in self.files.rglob('*') if p.is_file()}
                self.assertEqual(on_device, saves)
                copy = next(self.saves.iterdir())
                self.assertEqual({str(p.relative_to(copy)): p.read_bytes() for p in copy.rglob('*') if p.is_file()}, saves)
                self.game_made = set()
                self.start_game()

    def test_a_restore_of_a_copy_holding_shell_pushed_folders_puts_back_only_the_saves(self):
        copy = self.root / 'copy'
        (copy / 'check/bench').mkdir(parents=True)
        (copy / 'check/bench/drive.sh').write_text('true')
        (copy / 'gardens').mkdir()
        (copy / 'gardens/1.save').write_bytes(b'kept')
        subprocess.run(['adb', 'uninstall', 'io.github.bddapbot.cairnfold'], env=self.env, check=True)
        run = subprocess.run([str(script), '--restore', str(copy)], env=self.env, capture_output=True, text=True)
        self.assertEqual(run.returncode, 0, run.stderr)
        self.assertEqual((self.files / 'gardens/1.save').read_bytes(), b'kept')
        self.assertFalse((self.files / 'check').exists())

    def test_a_restore_onto_saves_that_have_grown_puts_the_copy_back(self):
        copy = self.root / 'copy'
        (copy / 'avatars').mkdir(parents=True)
        (copy / 'avatars/Wren.vrm').write_bytes(b'an older wren')
        (self.files / 'avatars/Moth.vrm').write_bytes(b'a newer moth')
        run = subprocess.run([str(script), '--restore', str(copy)], env=self.env, capture_output=True, text=True)
        self.assertEqual(run.returncode, 0, run.stderr)
        self.assertEqual((self.files / 'avatars/Wren.vrm').read_bytes(), b'an older wren')
        self.assertEqual((self.files / 'avatars/Moth.vrm').read_bytes(), b'a newer moth')

    def test_a_restore_of_a_copy_that_is_not_there_fails(self):
        run = subprocess.run([str(script), '--restore', str(self.root / 'nowhere')], env=self.env, capture_output=True, text=True)
        self.assertNotEqual(run.returncode, 0)
        self.assertIn('no copy of saves', run.stderr)

    def test_a_copy_shares_files_identical_to_an_earlier_one(self):
        earlier = self.saves / '20000101T000000Z/gardens/1.save'
        earlier.parent.mkdir(parents=True)
        earlier.write_bytes(b'the players\x00 garden')
        os.utime(earlier, (0, 0))
        self.assertEqual(self.install().returncode, 0)
        copy = next(d for d in self.saves.iterdir() if d != earlier.parent.parent)
        self.assertEqual((copy / 'gardens/1.save').stat().st_ino, earlier.stat().st_ino)

    def test_saves_that_cannot_be_copied_stop_the_run_before_the_uninstall(self):
        for fail in 'shell', 'pull':
            with self.subTest(fail=fail):
                run = self.install(FAKE_FAIL=fail)
                self.assertNotEqual(run.returncode, 0)
                self.assertIn('stopping', run.stderr)
                self.assertNotIn('uninstall', (self.quest / 'adb.log').read_text())
                self.assertEqual((self.files / 'gardens/1.save').read_bytes(), b'the players\x00 garden')
                (self.quest / 'adb.log').unlink()

    def test_a_backup_that_cannot_read_the_device_fails(self):
        run = subprocess.run([str(script), '--backup', str(self.root / 'copy')], env=dict(self.env, FAKE_FAIL='shell'),
                             capture_output=True, text=True)
        self.assertNotEqual(run.returncode, 0)

    def test_pushes_the_reinstalled_folder_refuses_at_first_are_tried_again(self):
        (self.files / 'record-sessions').write_text('')
        (self.files / 'sessions').mkdir()
        (self.files / 'sessions/1-2-3.jsonl').write_text('{}')
        run = self.install(FAKE_REFUSE='5')
        self.assertEqual(run.returncode, 0, run.stderr)
        self.assertEqual((self.quest / 'refused-pushes').read_text(), 'xxxxx')
        self.assertEqual((self.files / 'sessions/1-2-3.jsonl').read_text(), '{}')

    def test_a_restore_that_does_not_land_fails_loudly(self):
        for fail in 'push', 'corrupt':
            with self.subTest(fail=fail):
                run = self.install(FAKE_FAIL=fail)
                self.assertNotEqual(run.returncode, 0)
                self.assertIn('--restore', run.stderr)
                copy = next(self.saves.iterdir())
                self.assertEqual((copy / 'gardens/1.save').read_bytes(), b'the players\x00 garden')
                self.tearDown()
                self.setUp()

    def test_an_adb_failure_during_the_restore_names_the_copy_to_restore(self):
        run = self.install(FAKE_FAIL='shell-after-uninstall')
        self.assertNotEqual(run.returncode, 0)
        self.assertIn('--restore', run.stderr)

    def test_the_restore_a_renamed_build_names_acts_on_that_build(self):
        package = 'io.github.bddapbot.nestbisect'
        files = self.quest / f'sdcard/Android/data/{package}/files'
        (files / 'gardens').mkdir(parents=True)
        (files / 'gardens/1.save').write_bytes(b'the bisect garden')
        run = self.install(package=package, FAKE_FAIL='push')
        self.assertNotEqual(run.returncode, 0)
        suggested = shlex.split(run.stderr.split('restore them with: ')[1])
        (self.quest / 'adb.log').unlink()
        run = subprocess.run(suggested, env=self.env, capture_output=True, text=True)
        self.assertEqual(run.returncode, 0, run.stderr)
        log = (self.quest / 'adb.log').read_text()
        self.assertIn(package, log)
        self.assertNotIn('cairnfold', log)
        self.assertEqual((files / 'gardens/1.save').read_bytes(), b'the bisect garden')


if __name__ == '__main__':
    unittest.main()
