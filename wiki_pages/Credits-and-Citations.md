# Credits, References, and Borrowed-Code Attribution

Return to [[Home|Final Report]].

## References

1. Terasic, **DE1-SoC Board and User Manual resources**, https://www.terasic.com.tw/cgi-bin/page/archive.pl?CategoryNo=17&Language=English&No=870&PartNo=4 — hardware, pin and VGA peripheral background.
2. IBM, **Supported resolution timing charts**, https://www.ibm.com/docs/en/power9/9009-41G?topic=display-supported-resolution-timing-charts — 640 × 480 VGA timing reference.
3. GitHub Docs, **Adding or editing wiki pages**, https://docs.github.com/en/communities/documenting-your-project-with-wikis/adding-or-editing-wiki-pages — Wiki formatting and publishing guidance.
4. Chat GPT, **Coding assistance**, https://docs.github.com/en/communities/documenting-your-project-with-wikis/adding-or-editing-wiki-pages — Wiki formatting and publishing guidance

**Development assistance:** 
AI helped a lot when it came to efficiency and in depth explanations and examples on how complex elements should work. Most of the drawing coordinates used to create ranges that tell the VGA which pixels to give specified color to were given by AI (https://github.com/daleyfm/Click-Bait-FPGA-Final-Project/blob/7108b4df4e0a6e1afb8fb67eef61947ccec7d76a/bomb_explosion.v#L68-L150). We decided this was the most efficient and best way to do this since finding our own range of pixels for every object in our game would take an enormous amount of time and a lot of trial and error. AI also helped us understand and implement complex elements of the game that we were unable to figure out ourselves. Such elements included, first understanding how to draw to the VGA, collision logic and a scrollable visible screen (https://github.com/daleyfm/Click-Bait-FPGA-Final-Project/blob/7108b4df4e0a6e1afb8fb67eef61947ccec7d76a/Verilog2.v#L127-L132). We also used AI to help debug our verilog throughout the coding process, this is what also helped us a lot when it came to efficiency in making our game.
