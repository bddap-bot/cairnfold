import json
from pathlib import Path
import sys
import unittest

import numpy as np

from test_cues import _bands

ROOT = Path(__file__).parents[1]
MUSIC = ROOT / 'game/audio/music'
sys.path.insert(0, str(ROOT / 'scripts'))
import compose  # noqa: E402


def _above(x: np.ndarray, edge: float) -> float:
    power = np.abs(np.fft.rfft(x)) ** 2
    return float(power[np.fft.rfftfreq(len(x), 1 / compose.SR) > edge].sum() / power.sum())


class Music(unittest.TestCase):
    def test_winters_bells_are_no_brighter_than_the_rest_of_the_music(self) -> None:
        manifest = json.loads((ROOT / 'game/audio/music.json').read_text())
        measured = [_bands(MUSIC / f"{s['name']}.{stem}.ogg") for s in manifest for stem in s['stems'] if stem != 'bells']
        rest = [b for b in measured if b['peak'] > 0]
        ceiling = {k: max(b[k] for b in rest) for k in ('above 2000', 'above 3000', 'above 4000')}
        bells = [s['name'] for s in manifest if 'bells' in s['stems']]
        self.assertTrue(bells)
        for name in bells:
            b = _bands(MUSIC / f'{name}.bells.ogg')
            self.assertGreater(b['peak'], 0.05, f'{name} has its bells')
            for edge, most in ceiling.items():
                with self.subTest(section=name, band=edge):
                    self.assertLessEqual(b[edge], most, f'{name} bells {edge} Hz: {b[edge]:.4%} against {most:.4%}')

    def test_the_highest_bells_ring_nothing_piercing(self) -> None:
        """Struck alone at F#5, at or above the highest the festive layer plays, where a stem's average would hide an attack."""
        for name, bell, most in (('bell', compose.bell, (0.01, 1e-5)), ('jingle', compose.jingle, (0.04, 5e-5))):
            x = bell(compose.note('F#5'), 1.5, 1.0, np.random.default_rng(0))
            with self.subTest(bell=name):
                self.assertLess(_above(x, 2000), most[0])
                self.assertLess(_above(x, 3000), most[1])


if __name__ == '__main__':
    unittest.main()
