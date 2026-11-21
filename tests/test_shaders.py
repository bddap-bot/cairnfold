import re
import unittest

from sources import SRC, enum_members, enum_values, script_const, script_strings, shader_const, shader_named


def expanded(path):
    text = path.read_text()
    return re.sub(r'#include "res://src/([^"]+)"', lambda m: expanded(SRC / m.group(1)), text)


class Shaders(unittest.TestCase):
    def test_every_lit_surface_takes_lantern_light(self):
        # Lanterns are no Godot lights, so they light a surface only through given_back; lesson_dish's page has none.
        for path in sorted(set(SRC.glob('*.gdshader')) - {SRC / 'lesson_dish.gdshader'}):
            text = expanded(path)
            mode = re.search(r'^render_mode ([^;]*);', text, re.M)
            if not text.startswith('shader_type spatial') or (mode and 'unshaded' in mode.group(1)):
                continue
            body = text.split('void vertex()', 1)[-1]
            with self.subTest(shader=path.name):
                self.assertTrue(re.search(r'GIVE_HERE|given_(back|at|over|read)\(', body) and re.search(r'TAKE_GIVEN|EMISSION\s*\+?=', body))

    def test_shader_copies_match_their_scripts(self):
        # A size, index or layout a shader compiles in keeps its own copy; this names the source.
        pairs = [
            ('conure.gdshader', 'L', script_const('conure.gd', 'ALONG')),
            ('conure.gdshader', 'D', script_const('conure.gd', 'OUT')),
            ('conure.gdshader', 'BODY', script_const('conure.gd', 'BODY')),
            ('conure.gdshader', 'BILL', [enum_members('conure.gd', 'Patch').index('BILL')]),
            ('conure.gdshader', 'PATCHES', [len(enum_members('conure.gd', 'Patch'))]),
            ('water.gdshaderinc', 'DROWNS', script_const('water.gd', 'DROWNS')),
            ('bounce.gdshaderinc', 'READ_OUT', script_const('bounce.gd', 'OVER_ROOF')),
            ('water.gdshaderinc', 'DRY', script_const('terrain.gd', 'DRY')),
            ('interior.gdshaderinc', 'OPENING', script_const('interior.gd', 'OPENING')),
            ('interior.gdshaderinc', 'NO_ROOM', script_const('interior.gd', 'NO_ROOM')),
            ('ground.gdshaderinc', 'TILLED', script_const('ground.gd', 'TILLED')),
            ('terrain.gdshaderinc', 'FACTOR_RANGE', script_const('flora_cover.gd', 'FACTOR_RANGE')),
            ('stone_ground.gdshaderinc', 'STONE_ROOM', script_const('stone_styles.gd', 'ROOM')),
            ('budget_bar.gdshader', 'NO', script_const('hand.gd', 'REFUSED')[:3]),
            ('paint.glsl', 'TILE', script_const('brushwork.gd', 'TILE')),
            ('paint.glsl', 'FLAT', [enum_members('brushwork.gd', 'Brush').index('FLAT')]),
        ]
        pairs += [('paint.glsl', name, script_const('canvas.gd', name)) for name in ('PAPER', 'DAB', 'FLOW')]
        pairs += [('paint.glsl', name, [i]) for i, name in enumerate(enum_members('brushwork.gd', 'Medium'))]
        pairs += [('stone_bake.glsl', name, [i]) for i, name in enumerate(enum_members('stone_styles.gd', 'Kind'))]
        for shader, name, source in pairs:
            with self.subTest(shader=shader, name=name):
                self.assertEqual(shader_const(shader, name), source)

    def test_shader_codes_match_their_scripts(self):
        # Each name the shader gives a code is the script's member of that name, whose index or value is the code.
        snake = lambda name: re.sub(r'(?<=[a-z])(?=[A-Z])', '_', name).upper()
        sides = [
            ('stone.gdshaderinc', 'ELEMENT_', enum_values('palette.gd', 'Element')),
        ]
        animals = {'duck': 'duck.gd', 'sheep': 'sheep.gd', 'conure': 'conure.gd', 'owl': 'owls.gd', 'frog': 'frogs.gd', 'squirrel': 'squirrels.gd', 'snake': 'snakes.gd'}
        sides += [(f'{shader}.gdshader', 'PART_', enum_values(script, 'Part')) for shader, script in animals.items()]
        sides += [('book.gdshader', 'KIND_', enum_values('book.gd', 'Kind')), ('book_paint.gdshader', 'PART_', enum_values('book.gd', 'Part'))]
        for shader, prefix, members in sides:
            codes = members if isinstance(members, dict) else {name: i for i, name in enumerate(members)}
            named = shader_named(shader, prefix)
            with self.subTest(shader=shader, prefix=prefix):
                self.assertTrue(named)
                self.assertEqual(named, {name: float(codes[name]) for name in named if name in codes})
        bare = [(f'{shader}.gdshader', r'\bpart [=!<>]=? \d') for shader in animals]
        bare += [('book.gdshader', r'\bkind [=!]= \d'), ('book_paint.gdshader', r'\bpart [=!]= \d'), ('interior.gdshaderinc', r'\brow [=!<>]=? \d|return 0;'), ('grass.gdshader', r'\bdepth [<>]=? \d'), ('plant.gdshaderinc', r'\bdepth [<>]=? \d')]
        for shader, code in bare:
            with self.subTest(shader=shader):
                self.assertNotRegex((SRC / shader).read_text(), code)

    def test_no_script_sets_a_parameter_no_shader_declares(self):
        declared = set(re.findall(r'^[ \t]*(?:global |instance )?uniform [^;=:\[]*?(\w+)[ \t]*(?:\[\w*\])?[ \t]*[:=;]', '\n'.join(p.read_text() for p in SRC.glob('*.gdshader*')), re.M))
        for path in sorted(SRC.glob('*.gd')):
            for name in re.findall(r'(?:shader_parameter|global_shader_parameter_set)\(&?"(\w+)"|"shader_parameter/(\w+)"', path.read_text()):
                with self.subTest(script=path.name, name=max(name)):
                    self.assertTrue(max(name) in declared)

    def test_a_dab_is_laid_over_all_it_reaches(self):
        laid = re.search(r'else ([\d.]+)\) \+ ([\d.]+)$', (SRC / 'canvas.gd').read_text(), re.M)
        reached = re.search(r'float reach = d\.a\.z \* ([\d.]+) \+ ([\d.]+);', (SRC / 'paint.glsl').read_text())
        self.assertEqual(laid.groups(), reached.groups())


if __name__ == '__main__':
    unittest.main()
