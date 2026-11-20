# Art style look-dev mockup

A small 3D Old City street (taxi, auto-rickshaw, city bus, chai stall, Charminar) rendered in the three candidate art styles from the requirements document:

- **A. Ink and watercolour** (recommended): toon lighting, wobbly ink outlines from depth and normal edges, colour bleed, pigment pooling at colour borders, paper grain.
- **B. Gouache painterly**: Kuwahara filter over smooth lighting, canvas weave, soft lines.
- **C. Clean cel**: two-band toon lighting with crisp outlines.
- **D. Semi-realistic**: PBR materials (glossy paint, metal, glass), sky-based reflections, screen-space ambient occlusion, ACES tone mapping and vignette.
- **E. Painted realism**: the same PBR lighting finished with a light Kuwahara brush pass, brush-stroke texture and faint silhouette lines.

Day, golden hour and night lighting are included. Open `index.html` in a browser (it loads three.js 0.147 from jsDelivr), drag to orbit the camera, and watch the fps counter.

This is a browser prototype of the shading recipe. The same post-process logic (depth and normal edge detection, noise-driven bleed, paper texture, Kuwahara) will be ported to Godot 4 shaders in Phase 0 once a style is chosen.

Screenshots are in `screenshots/` (rendered with software WebGL, so the fps shown there is not representative).
