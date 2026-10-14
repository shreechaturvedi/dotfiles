# Toggle the active window between full width and a centered reading column.
# usage: map <key> kitten toggle_width.py [fraction=0.6] [min_cols=80] [max_cols=120]
#
# Narrow mode targets `fraction` of the window but clamps the column count, so
# eye travel stays roughly constant whether the window is on a laptop or a 5K
# display. Runs inside kitty, so it measures real pixels and sees the DPI.
import math

from kittens.tui.handler import result_handler
from kitty.fast_data_types import get_os_window_size

WIDE_PAD = 10  # pt, matches the top/bottom padding in kitty.conf


def main(args: list[str]) -> None:
    pass


@result_handler(no_ui=True)
def handle_result(args: list[str], answer: None, target_window_id: int, boss) -> None:
    w = boss.window_id_map.get(target_window_id)
    if w is None:
        return
    fraction, min_cols, max_cols = 0.6, 80, 120
    extra = args[1:]
    if len(extra) > 0: fraction = float(extra[0])
    if len(extra) > 1: min_cols = int(extra[1])
    if len(extra) > 2: max_cols = int(extra[2])

    g = w.geometry
    if not g.xnum:
        return
    cell = (g.right - g.left) / g.xnum
    total = (g.right - g.left) + g.spaces.left + g.spaces.right
    sz = get_os_window_size(w.os_window_id) or {}
    px_per_pt = (sz.get('xdpi') or 72) / 72
    wide_px = WIDE_PAD * px_per_pt

    # anything padded more than a cell past the wide padding counts as narrow
    if g.spaces.left > wide_px + cell:
        pad = WIDE_PAD
    else:
        full = int((total - 2 * wide_px) // cell)
        cols = min(max(round(full * fraction), min_cols), max_cols, full)
        # floor so rounding never costs the last column
        pad = max(WIDE_PAD, math.floor((total - cols * cell) / 2 / px_per_pt * 10) / 10)
    boss.call_remote_control(w, ('set-spacing', f'padding-left={pad:.1f}', f'padding-right={pad:.1f}'))
