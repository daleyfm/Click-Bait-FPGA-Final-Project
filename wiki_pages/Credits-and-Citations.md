# Credits, References, and Borrowed-Code Attribution

Return to [[Home|Final Report]].

## Attribution policy for this submission

The course requires citations for any design elements borrowed from classmates or external sources, including **links to the original users/resources and highlighted locations in our code**. Each member must review the final `.v` files and identify borrowed implementations, templates, algorithms or graphics. **Do not submit a generic list of citations as though it proves all code is original.**

The material in this package confirms the implemented techniques but does not identify every external author. Fill the table below truthfully before submission.

| Feature or borrowed component | Original author or account | Link to original material | Where it appears in our project | What we changed |
|---|---|---|---|---|
| FPGA pin assignments / board mapping | [Credit actual source used, e.g. Terasic manual or course lab] | [ACTUAL URL] | [`click_bait.qsf`](https://github.com/YOUR_USERNAME/YOUR_REPOSITORY/blob/main/click_bait.qsf) | [Describe] |
| VGA timing logic, if adapted from a class example | [Name / username] | [ACTUAL URL] | [`Verilog2.v`, relevant lines](https://github.com/YOUR_USERNAME/YOUR_REPOSITORY/blob/main/Verilog2.v#L1-L40) | [Describe] |
| Sprite drawing, if adapted | [Name / username] | [ACTUAL URL] | [LINK TO EXACT FILE AND LINES] | [Describe] |
| Any other borrowed Verilog | [Name / username] | [ACTUAL URL] | [LINK TO EXACT FILE AND LINES] | [Describe] |

Delete rows that do not apply. Add rows for **every** actual borrowed implementation. An algorithm's general principle being standard knowledge does not automatically mean a particular implementation was copied.

### Highlight exact source lines

Once your repo exists, append a line range to the GitHub source URL. For example:

```text
https://github.com/YOUR_USERNAME/YOUR_REPOSITORY/blob/main/collision_detector.v#L15-L25
```

GitHub displays and highlights the specified code lines. If code comes from a teammate or another GitHub account, provide the person's profile and original source link alongside **our** code link.

A useful attribution entry explains the change, for example: “The 640 × 480 sync-porch structure was introduced in [class exercise], then adapted to a 25 MHz derived clock and our single-clock-enabled counter implementation; see [source] and [our lines].” This is a **format example**, not a claim about actual provenance.

## Technical background references (not claims of copied code)

These sources provide useful background context for the design, but listing them **does not establish that our Verilog was adapted from them**:

1. Terasic, **DE1-SoC Board and User Manual resources**, https://www.terasic.com.tw/cgi-bin/page/archive.pl?CategoryNo=17&Language=English&No=870&PartNo=4 — hardware, pin and VGA peripheral background.
2. IBM, **Supported resolution timing charts**, https://www.ibm.com/docs/en/power9/9009-41G?topic=display-supported-resolution-timing-charts — 640 × 480 VGA timing reference.
3. GitHub Docs, **Adding or editing wiki pages**, https://docs.github.com/en/communities/documenting-your-project-with-wikis/adding-or-editing-wiki-pages — Wiki formatting and publishing guidance.

## Team and assistance disclosures

**Team members and contributions:**

- [MEMBER / GITHUB PROFILE]: [Specific design / code / verification responsibility]
- [MEMBER / GITHUB PROFILE]: [Specific design / code / verification responsibility]
- [MEMBER / GITHUB PROFILE]: [Specific design / code / verification responsibility]

**Development assistance:** [Document permitted assistance, including help from classmates, teaching staff, or AI tools, based on what was actually used and your instructor's disclosure rules. If ChatGPT was used to brainstorm, debug or draft code, describe that honestly and identify the affected components or commits where possible. User-specific conversation share links can be added if appropriate and allowed.]

**Other borrowed visuals or code:** [List any images, fonts, code templates, or artwork taken from other creators; provide license and links.]
