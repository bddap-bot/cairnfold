import ctypes
from pathlib import Path
import subprocess
import tempfile
import unittest

script = Path(__file__).parents[1] / 'scripts/weaken_unique.py'
# g++ marks a template's static as unique, as libstdc++ does its facet ids.
source = '''template <class T> struct Shared { static int value; };
template <class T> int Shared<T>::value = 0;
extern "C" void put(int v) { Shared<int>::value = Shared<long>::value = v; }
extern "C" int get_int() { return Shared<int>::value; }
extern "C" int get_long() { return Shared<long>::value; }
'''


class ALibraryKeepsItsStatics(unittest.TestCase):
    def test_only_the_rewritten_library_keeps_its_own(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / 'shared.cpp').write_text(source)

            def seen_by_second(name, rewrite):
                first, second = root / f'{name}1.so', root / f'{name}2.so'
                for lib in (first, second):
                    subprocess.run(['g++', '-shared', '-fPIC', f'-Wl,-soname,{lib.name}', '-o', str(lib),
                                    str(root / 'shared.cpp')], check=True)
                if rewrite:
                    subprocess.run([str(script), str(first)], check=True, capture_output=True)
                a, b = ctypes.CDLL(str(first)), ctypes.CDLL(str(second))
                a.put(42)
                self.assertEqual((a.get_int(), a.get_long()), (42, 42))
                return b.get_int(), b.get_long()

            # Rewritten first: a unique symbol, once bound, holds for every library loaded after it.
            self.assertEqual(seen_by_second('own', True), (0, 0))
            self.assertEqual(seen_by_second('unique', False), (42, 42))


if __name__ == '__main__':
    unittest.main()
