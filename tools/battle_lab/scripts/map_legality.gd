extends RefCounted
## Shared topology rule. '#' blocks movement; '.' and 'F' are passable.
## Deployment restrictions do not change ground connectivity.
static func validate_map(map_data: Dictionary) -> Array[String]:
    var errors: Array[String] = []
    var dimensions := _dimensions(map_data)
    var width := dimensions.x
    var height := dimensions.y
    if width <= 0 or height <= 0:
        errors.append("地图尺寸必须为正整数")
        return errors
    if not map_data.has("terrain"):
        return errors # The format defines omitted terrain as all ground.
    var raw = map_data["terrain"]
    if not raw is Array or raw.size() != height:
        errors.append("地图地形行数与高度不一致")
        return errors
    for row in raw:
        if not row is String or row.length() != width:
            errors.append("地图地形必须为与宽度一致的字符串行")
            return errors
    for gap in find_diagonal_gaps(map_data):
        var cell: Vector2i = gap["top_left"]
        var walls: Array = gap["walls"]
        errors.append("地图存在对角缝：第 %d–%d 行、第 %d–%d 列，障碍位于 (%d,%d) 与 (%d,%d)。请连接障碍的整条边，或移除其中一格障碍。（坐标从1开始）" % [cell.y+1,cell.y+2,cell.x+1,cell.x+2,walls[0].x+1,walls[0].y+1,walls[1].x+1,walls[1].y+1])
    var regions := find_walkable_components(map_data)
    if regions.is_empty():
        errors.append("地图至少需要一个非障碍格")
    elif regions.size() > 1:
        var samples: Array[String] = []
        for region in regions:
            var cell: Vector2i = region["representative"]
            samples.append("(%d,%d)：%d格" % [cell.x+1,cell.y+1,int(region["size"])])
        errors.append("地图不连通：所有非障碍格（含F固定远程位）必须四方向连通，当前有%d个区域。区域示例 %s。（坐标从1开始）" % [regions.size(),"；".join(samples)])
    return errors

## BFS，O(width*height)。F与普通地面一样可通行，部署标记不影响连通性。
static func find_walkable_components(map_data: Dictionary) -> Array[Dictionary]:
    var regions: Array[Dictionary] = []
    var dimensions := _dimensions(map_data)
    var width := dimensions.x
    var height := dimensions.y
    if width <= 0 or height <= 0: return regions
    if not map_data.has("terrain"):
        regions.append({"representative":Vector2i.ZERO,"size":width*height})
        return regions
    var rows = map_data["terrain"]
    if not rows is Array or rows.size() != height: return regions
    for row in rows:
        if not row is String or row.length() != width: return regions
    var seen := PackedByteArray()
    seen.resize(width*height)
    seen.fill(0)
    for y in range(height):
        for x in range(width):
            var index := y*width+x
            if rows[y][x] == "#" or seen[index] != 0: continue
            seen[index] = 1
            var queue: Array[Vector2i] = [Vector2i(x,y)]
            var head := 0
            while head < queue.size():
                var cell := queue[head]
                head += 1
                for offset in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]:
                    var next: Vector2i = cell + offset
                    if next.x < 0 or next.y < 0 or next.x >= width or next.y >= height: continue
                    var next_index := next.y*width+next.x
                    if seen[next_index] != 0 or rows[next.y][next.x] == "#": continue
                    seen[next_index] = 1
                    queue.append(next)
            regions.append({"representative":Vector2i(x,y),"size":queue.size()})
    return regions

static func find_diagonal_gaps(map_data: Dictionary) -> Array[Dictionary]:
    var gaps: Array[Dictionary] = []
    var dimensions := _dimensions(map_data)
    var width := dimensions.x
    var height := dimensions.y
    var rows = map_data.get("terrain", [])
    if width < 2 or height < 2 or not rows is Array or rows.size() != height:
        return gaps
    for row in rows:
        if not row is String or row.length() != width:
            return gaps
    for y in range(height-1):
        for x in range(width-1):
            var a: bool = rows[y][x] == "#"
            var b: bool = rows[y][x+1] == "#"
            var c: bool = rows[y+1][x] == "#"
            var d: bool = rows[y+1][x+1] == "#"
            if a == d and b == c and a != b:
                var walls: Array = [Vector2i(x,y),Vector2i(x+1,y+1)] if a else [Vector2i(x+1,y),Vector2i(x,y+1)]
                gaps.append({"top_left":Vector2i(x,y),"corner":Vector2i(x+1,y+1),"walls":walls})
    return gaps

static func _dimensions(map_data: Dictionary) -> Vector2i:
    var values: Array[int] = []
    for key in ["width","height"]:
        var value = map_data.get(key, null)
        if not (value is int or value is float): return Vector2i.ZERO
        var number := float(value)
        if not is_finite(number) or number <= 0 or number != floor(number) or number > 2147483647:
            return Vector2i.ZERO
        values.append(int(number))
    return Vector2i(values[0],values[1])
