# w149-integ: Wave 149 integration (main)

## Log
- Start: origin/main d13d3060. Branches: look 3c554ce5, autogfx 7fe7df98 (has look), speed 68adff35, play 58d63feb, freedom 6d313b7a (has look).
- Disk at start: 2.9 GB free. Godot only under flock /tmp/w137_godot.lock.
- Merged all five (442fac08). No deleted files. Audio folder 4,359 bytes under 27 MB. No WorldBake source changed (no rebake).
- test_w149: 25/26 at first. view_window failed: roof culling (look) against the lens wedge (speed). Fixed: update_streaming and late_view give roof clutter back; flat camera = no roof test; the test excuses a hidden roof piece only with its own line of sight. SnakeVerbs freed-target script error fixed (test_w149_zip_kick_freed).
