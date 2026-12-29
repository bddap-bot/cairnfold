# What the draw order of masonry and trees costs the Quest 2

One Quest 2, each group's builds interleaved and mirrored, two runs of each, the ladder pinned at its bottom step
(`demo/long-houses-ab.json` at the fit step, the same rung). `crowns.json` lists the GPU ms of the runs. Builds are
a7852e93, that commit with the one change named, and the older 1ea4b595. The first phases of a launch may read high while
pipelines compile (`flora/aerial`, 1ea4b595's `r15/aerial`, one `cottage/low-aerial` at 10.39).

| Group | Scene | Sitting |
| --- | --- | --- |
| bisect, trees in view | `demo/village-behind-trees.json`, 64 planted trees between the aerial eye and the walls | 1 |
| bisect, trees beside | the same, the trees planted around (48, -12) | 1 |
| trees in view, trees beside | the same two | 2 for crowns and bushes first, 3 for the other two builds |
| long houses | `demo/long-houses-ab.json` | as above |
| shipped gardens | `demo/starts.json` with its `quality` step at 99, the bottom | 3 |
