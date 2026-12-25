class_name Market
## Static layout of the market square: a loop of four lanes around a centre block.

const SCREEN := Rect2(0, 0, 1280, 720)
const PLAZA := Rect2(260, 130, 760, 500)
const LANE_HALF := 50.0
const LANES_X: Array[float] = [460.0, 820.0]  # vertical lanes
const LANES_Y: Array[float] = [260.0, 500.0]  # horizontal lanes
## Visitors turn around this far inside the plaza, so that a bollard standing in
## the entrance covers everybody in the lane.
const LANE_END_INSET := Vector2(90, 70)

## The block in the middle: the Christmas tree with a stall on either side.
const CENTRE := Rect2(510, 310, 260, 140)

## Solid blocks that the bollard cannot pass through.
const BLOCKS: Array[Rect2] = [
	Rect2(260, 130, 150, 80), Rect2(510, 130, 260, 80), Rect2(870, 130, 150, 80),
	Rect2(260, 310, 150, 140), CENTRE, Rect2(870, 310, 150, 140),
	Rect2(260, 550, 150, 80), Rect2(510, 550, 260, 80), Rect2(870, 550, 150, 80),
]


## Each approach is [point on the plaza edge, driving direction].
static func approaches() -> Array:
	var result := []
	for x in LANES_X:
		result.append([Vector2(x, PLAZA.position.y), Vector2.DOWN])
		result.append([Vector2(x, PLAZA.end.y), Vector2.UP])
	for y in LANES_Y:
		result.append([Vector2(PLAZA.position.x, y), Vector2.RIGHT])
		result.append([Vector2(PLAZA.end.x, y), Vector2.LEFT])
	return result


## Every row of stalls, for drawing.
static func stall_rows() -> Array[Rect2]:
	var rows: Array[Rect2] = []
	for block in BLOCKS:
		if block != CENTRE:
			rows.append(block)
	rows.append(Rect2(CENTRE.position, Vector2(75, CENTRE.size.y)))
	rows.append(Rect2(CENTRE.end.x - 75, CENTRE.position.y, 75, CENTRE.size.y))
	return rows


## Walking graph for visitors, as grid coordinates. Column and row 0 and 3 are
## the lane ends, 1 and 2 are the lanes themselves.
static func node_position(cell: Vector2i) -> Vector2:
	var xs := [PLAZA.position.x + LANE_END_INSET.x, LANES_X[0], LANES_X[1], PLAZA.end.x - LANE_END_INSET.x]
	var ys := [PLAZA.position.y + LANE_END_INSET.y, LANES_Y[0], LANES_Y[1], PLAZA.end.y - LANE_END_INSET.y]
	return Vector2(xs[cell.x], ys[cell.y])


static func is_walkable(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.x > 3 or cell.y < 0 or cell.y > 3:
		return false
	return cell.x in [1, 2] or cell.y in [1, 2]


static func random_cell() -> Vector2i:
	while true:
		var cell := Vector2i(randi_range(0, 3), randi_range(0, 3))
		if is_walkable(cell):
			return cell
	return Vector2i.ONE


## Only steps along a lane count: some lane ends are neighbours in the grid but
## have stalls between them.
static func random_neighbour(cell: Vector2i) -> Vector2i:
	var options: Array[Vector2i] = []
	for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var along_lane: bool = (cell.x in [1, 2]) if step.x == 0 else (cell.y in [1, 2])
		if along_lane and is_walkable(cell + step):
			options.append(cell + step)
	return options.pick_random()


## Keeps a circle on the plaza and pushes it out of all blocks. In this order, because the
## other way round the edge of the plaza could push it back into a block.
static func resolve_circle(pos: Vector2, radius: float) -> Vector2:
	var margin := Vector2.ONE * radius
	pos = pos.clamp(PLAZA.position + margin, PLAZA.end - margin)
	for block in BLOCKS:
		var nearest := pos.clamp(block.position, block.end)
		var offset := pos - nearest
		if offset.is_zero_approx():
			# Centre is inside the block: leave through the closest side.
			var exits := {
				Vector2(block.position.x - radius, pos.y): pos.x - block.position.x,
				Vector2(block.end.x + radius, pos.y): block.end.x - pos.x,
				Vector2(pos.x, block.position.y - radius): pos.y - block.position.y,
				Vector2(pos.x, block.end.y + radius): block.end.y - pos.y,
			}
			var best := INF
			for exit: Vector2 in exits:
				if exits[exit] < best and PLAZA.has_point(exit):
					best = exits[exit]
					pos = exit
		elif offset.length() < radius:
			pos = nearest + offset.normalized() * radius
	return pos
