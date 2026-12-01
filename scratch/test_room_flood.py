with open('src/LevelData.cpp', 'r', encoding='utf-8') as f:
    text = f.read()

import re
m = re.search(r'const int LevelData::s_level1Map\[48\]\[48\] = \{([\s\S]*?)\n\};', text)
if m:
    lines = m.group(1).strip().split('\n')
    grid = []
    for line in lines:
        line = line.strip().strip('{').rstrip('},').strip()
        if line:
            row = [int(x.strip()) for x in line.split(',') if x.strip()]
            if row:
                grid.append(row)

    H = len(grid)
    W = len(grid[0])
    print(f'Parsed grid: {H}x{W}')

    def flood_room(r_start, c_start):
        visited = set()
        queue = [(r_start, c_start)]
        visited.add((r_start, c_start))
        while queue:
            r, c = queue.pop(0)
            for dr, dc in [(-1,0), (1,0), (0,-1), (0,1)]:
                nr, nc = r + dr, c + dc
                if 0 <= nr < H and 0 <= nc < W:
                    if (nr, nc) not in visited:
                        tile = grid[nr][nc]
                        # 1=Wall, 10=Door, 11=DoorPocket
                        if tile != 1 and tile != 10 and tile != 11:
                            visited.add((nr, nc))
                            queue.append((nr, nc))
        return visited

    storage_tiles = flood_room(9, 23)
    min_r = min(r for r,c in storage_tiles)
    max_r = max(r for r,c in storage_tiles)
    min_c = min(c for r,c in storage_tiles)
    max_c = max(c for r,c in storage_tiles)
    print(f'Storage room flood: rows {min_r}..{max_r}, cols {min_c}..{max_c}, total tiles: {len(storage_tiles)}')

    print('Sentinel 1 (9, 20) in storage room:', (9, 20) in storage_tiles)
    print('Sentinel 2 (9, 26) in storage room:', (9, 26) in storage_tiles)
    for dr_r, dr_c in [(7, 19), (7, 23), (7, 27), (12, 19), (12, 27)]:
        print(f'Drone at ({dr_r}, {dr_c}) in storage room:', (dr_r, dr_c) in storage_tiles)

    print('Outside player at (15, 23) in storage room:', (15, 23) in storage_tiles)
