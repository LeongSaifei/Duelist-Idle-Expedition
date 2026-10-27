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
    return errors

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
