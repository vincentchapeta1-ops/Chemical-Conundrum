class_name MoleculeView
extends Control
## Draws atoms as shaded balls in their CPK colors, sized by element.
##
## show_shape(): a ball-and-stick model of a substance's real 3D shape (see
## GameState.SHAPES), turning slowly so you can see it from every side.
## show_loose(): atoms not joined to anything yet, in a row by element, for
## the lab's model builder (a made-up shape would teach the wrong one).

const SPIN := 0.55        # radians a second, around the upright axis
const TILT := 0.32        # tipped toward you, so depth shows as it turns
const START := 0.65       # starting turn: a three-quarter view
const LIGHT := Vector2(-0.3, -0.35)   # where the shine on each ball is

var empty_text := ""
var _atoms: Array = []    # [element, Vector3 position in ångströms]
var _bonds: Array = []    # [i, j, dashed]
var _spin := false
var _turn := START
var _px_per_a := 60.0     # most pixels per ångström (fit to the box if bigger)


## The real shape: {"atoms": [[el, Vector3], ...], "bonds": [[i, j] or [i, j, "dashed"], ...]}.
func show_shape(shape: Dictionary) -> void:
	_atoms = []
	var mid := Vector3.ZERO
	for a in shape["atoms"]:
		mid += a[1]
	mid /= maxf(1.0, shape["atoms"].size())
	for a in shape["atoms"]:
		_atoms.append([a[0], a[1] - mid])
	_bonds = []
	for b in shape["bonds"]:
		_bonds.append([b[0], b[1], b.size() > 2 and b[2] == "dashed"])
	_spin = true
	_turn = START
	_px_per_a = 130.0
	queue_redraw()


## Atoms not bonded to anything: `counts` is element -> how many, in order.
func show_loose(counts: Dictionary) -> void:
	_atoms = []
	_bonds = []
	var x := 0.0
	var first := true
	for el in counts:
		if counts[el] <= 0:
			continue
		var r := size_of(el)
		if not first:
			x += 0.7                       # a gap between kinds of atom
		first = false
		for i in counts[el]:
			x += r
			_atoms.append([el, Vector3(x, 0, 0)])
			x += r + 0.12
	for a in _atoms:
		a[1] = a[1] - Vector3(x / 2.0, 0, 0)
	_spin = false
	_turn = 0.0
	_px_per_a = 55.0
	queue_redraw()


static func size_of(el: String) -> float:
	return GameState.ATOMS.get(el, {}).get("size", 0.45)


func _process(delta: float) -> void:
	if _spin and is_visible_in_tree():
		_turn += SPIN * delta
		queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	if _atoms.is_empty():
		if empty_text != "":
			var w := font.get_string_size(empty_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			draw_string(font, size / 2.0 + Vector2(-w / 2.0, 6), empty_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.6, 0.6, 0.7))
		return
	var turn := Basis(Vector3.RIGHT, TILT if _spin else 0.0) * Basis(Vector3.UP, _turn)
	# Fit the model in the box. As it turns about the upright axis an atom
	# swings out as far as its distance from that axis; the tilt adds a little
	# of that swing to its height.
	var wide := 0.1
	var tall := 0.1
	for a in _atoms:
		var p: Vector3 = a[1]
		var r := size_of(a[0])
		var out := Vector2(p.x, p.z).length() if _spin else absf(p.x)
		wide = maxf(wide, out + r)
		tall = maxf(tall, (absf(p.y) * cos(TILT) + out * sin(TILT) if _spin else absf(p.y)) + r)
	var px := minf(_px_per_a, minf(size.x * 0.4 / wide, size.y * 0.4 / tall)) if _spin \
		else minf(_px_per_a, size.x * 0.48 / wide)
	var eye := maxf(wide, tall) * 4.0  # how far away we look from (for perspective)
	var at: Array = []                # [screen point, depth, how much nearer things grow]
	for a in _atoms:
		var p: Vector3 = turn * a[1]
		var grow := eye / (eye - p.z)
		at.append([size / 2.0 + Vector2(p.x, -p.y) * px * grow, p.z, grow])
	# Painter's order: farthest first. A bond sits between its two atoms.
	var order: Array = []
	for i in _atoms.size():
		order.append([at[i][1], i, -1])
	for b in _bonds:
		order.append([(at[b[0]][1] + at[b[1]][1]) / 2.0 - 0.01, b[0], b[1]])
	order.sort_custom(func(u, v): return u[0] < v[0])
	for o in order:
		if o[2] >= 0:
			_stick(at[o[1]], at[o[2]], px, _bond_dashed(o[1], o[2]))
		else:
			var a: Array = _atoms[o[1]]
			_ball(at[o[1]][0], size_of(a[0]) * px * at[o[1]][2], GameState.ATOMS[a[0]]["color"], a[0], font)


func _bond_dashed(i: int, j: int) -> bool:
	for b in _bonds:
		if (b[0] == i and b[1] == j) or (b[0] == j and b[1] == i):
			return b[2]
	return false


func _stick(a: Array, b: Array, px: float, dashed: bool) -> void:
	var w: float = 0.16 * px * (a[2] + b[2]) / 2.0
	if dashed:
		draw_dashed_line(a[0], b[0], Color(0.85, 0.85, 0.9, 0.85), maxf(2.0, w * 0.45), 9.0)
		return
	draw_line(a[0], b[0], Color(0.12, 0.12, 0.15), w + 3.0, true)
	draw_line(a[0], b[0], Color(0.72, 0.72, 0.76), w, true)


## A ball lit from the upper left: dark rim, lighter toward the shine.
func _ball(p: Vector2, r: float, c: Color, label: String, font: Font) -> void:
	var steps := 7
	for k in steps:
		var t := float(k) / (steps - 1)
		draw_circle(p + LIGHT * r * 0.9 * t, r * (1.0 - 0.78 * t), c.darkened(0.5).lerp(c.lightened(0.3), t))
	draw_circle(p + LIGHT * r * 1.2, r * 0.16, Color(1, 1, 1, 0.55))
	draw_arc(p, r, 0, TAU, 40, Color(0, 0, 0, 0.55), 1.5, true)
	if r < 11.0:
		return
	var fs := clampi(int(r * 0.75), 12, 30)
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tc := Color.BLACK if c.get_luminance() > 0.55 else Color.WHITE
	draw_string(font, p + Vector2(-w / 2.0, fs * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tc)
