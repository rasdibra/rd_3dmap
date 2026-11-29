<img width="1919" height="1051" alt="image" src="https://github.com/user-attachments/assets/eaa22193-f200-4e43-bebf-17f0c262bbc1" />

<img width="1919" height="1057" alt="image" src="https://github.com/user-attachments/assets/117a1e77-360b-46ba-b733-253e0af25b36" />
# rd_3dmap 1.12
Full replacement of the normal pause map: ESC opens the aerial map directly, ESC/EXIT returns to gameplay. No native pause tabs in this mode. Vehicle and on-foot access use the same camera. Native waypoint plus GPS multi-route configured for both walking and driving; may conflict with other resources owning GPS multi-route. No teleport/freeze of the player or vehicle; a moving vehicle can coast while controls are disabled, so stop before using the map. Static blips use custom icons, not exact native assets. Real route rendering depends on the native route being available. No changes to tuff-hud. Local entity hiding is not an anti-cheat guarantee. Test in FiveM before production.
Install: replace rd_3dmap folder, ensure rd_3dmap. Stop the resource to restore native pause controls.

## 1.13 waypoint toggle
Click the existing waypoint icon to remove it, its 3D marker and owned GPS route. Other blip artwork is unchanged. Live FiveM testing required.

## 1.14 Native sprite rendering
Reads active static coordinate blips and uses original sprite IDs. Local web/blips/<id>.webp preferred, public GitHub fallback otherwise. Assets not bundled; copy files for offline use. Color tint is approximate, dynamic entity blips remain excluded for RP privacy. Custom streamed sprite overrides not supported. Live FiveM test pending.

## 1.15 — stability and optional postal labels
- Fixed player ped scope in render loop, cached own vehicle, 30 Hz pin projection/NUI updates (camera remains per-frame), removed duplicate delayed GPS recreation on exit, cached missing sprite requests.
- Postal labels are optional and use real x/y/code JSON from your existing nearest-postal resource or a local postals.json. Use the SAME dataset as your satellite map. Set Config.Postals.Resource and File to match your resource. If client-side cross-resource file access is unavailable, copy the matching JSON into rd_3dmap/postals.json. Restart. Labels appear at closer zoom when terrain height is available. No postal dataset bundled; no fabricated coordinates. Source: https://github.com/DevBlocky/nearest-postal .
- Native sprite assets still use remote fallback unless local .webp files are supplied. For production offline operation, populate web/blips/ before deployment.
- GPS multi-route uses a shared game facility; other GPS resources can conflict. Camera streaming and anti-spying limitations remain. Never open while driving a moving vehicle; controls are disabled during map mode.
- Staging checks: ESC open/close on foot and stationary vehicle; repeated open/close; pan/rotate/zoom; waypoint select/toggle and native GPS on foot/in vehicle; existing script blips; postal labels matched to current dataset; resource stop while map open; check F8 and resmon during all tests. No guaranteed FPS or bug-free runtime. Lua 5.4 compile-only and Node syntax checks passed; no FiveM runtime available.

## 1.18 Safe streaming
Default camera travel is limited to 1800 m from opening position; zoom maximum 2400 m. Focus updates at most once per second and only after movement. Postal labels use approximate center elevation and capped nearest candidates, without individual ground probes. This reduces streaming and CPU pressure but is not a proven engine pool crash fix. Runtime testing required.

## v1.19 full world
Removed player-relative 1800m restriction; absolute MapBounds remain. Streaming throttle and overlay limits retained. Postal visibility height increased to 2400m; dataset still required. Runtime crash testing pending.

## v1.20
Hold either Shift for 2x WASD / drag speed (configurable). Full map bounds unchanged. NUI projects fixed world anchors using frame-rate camera packets; postal selection no longer uses changing screen cells. Postal datasets without Z use a fixed configurable 35m elevation, which can be inaccurate in hills. No additional terrain queries. Runtime alignment and performance require FiveM testing.
