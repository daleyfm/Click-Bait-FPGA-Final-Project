# Publishing the final project to GitHub

**The course report must actually be in the GitHub Wiki.** Uploading `wiki_pages/Home.md` to the main repository alone does not publish it as a Wiki page.

## A. Create your main repository

1. Sign in to GitHub and choose **New repository**. Suggested repository name: `Click-Bait-FPGA-Fishing-Game`.
2. Set visibility to **Public** if your course expects a public deliverable. If you require private visibility, check your GitHub plan: GitHub Free supports Wikis on public repositories, while private Wiki support depends on plan.
3. Create the repository. You can initialize it with a README if desired.
4. Upload the **contents** of this project's root directory (Verilog sources, Quartus `.qpf`/`.qsf`, README, reports and media folder). **Do not upload the big original 33 MB ZIP or its `db/` folder.**
5. Commit the files. Verify `click_bait.qpf` and `Verilog2.v` are visible at the repository root.

GitHub web UI: use **Add file → Upload files** and drag the unzipped folder contents. If nested directory uploads are awkward, use GitHub Desktop or `git`. Web upload has a 25 MiB **per-file** limit; all files in this cleaned project are below this threshold.

## B. Enable GitHub Wiki

1. Open the repository's **Settings** tab. Under **Features**, enable **Wikis** if not already checked.
2. Open **Wiki** in the repository tab bar.
3. Start with **Create the first page**, title **Home**, and paste the contents of `wiki_pages/Home.md` in **Markdown** mode. Save.
4. Click **New Page**, and make pages named **Architecture**, **Setup-and-Controls**, **Testing-and-Results**, and **Credits-and-Citations**, copying from the matching `.md` files. Save each page.
5. For a navigation sidebar, GitHub supports an `_Sidebar.md` file in the Wiki git repository. The easiest approach for a full sidebar is to create the initial `Home` page first, then clone the Wiki repo (`https://github.com/YOUR_USERNAME/YOUR_REPOSITORY.wiki.git`), copy the supplied `.md` Wiki files, and push. This is optional; the pages themselves matter most for grading.

**Power-user route for all Wiki pages (after first Wiki page exists):**

```bash
git clone https://github.com/YOUR_USERNAME/YOUR_REPOSITORY.wiki.git
cd YOUR_REPOSITORY.wiki
# Copy all .md files from the local wiki_pages folder into this directory.
git add .
git commit -m "Add final project wiki report and supporting pages"
git push origin master
```

Check `git branch --show-current` and push the current Wiki branch if it is not called `master`.

## C. Complete the grading evidence

1. Update team names/course details on the Wiki Home page.
2. Capture real screenshots/photos of the DE1-SoC setup and game. Upload to main repo `media/` and embed them in the Wiki pages.
3. Record a demo and post it on YouTube. Replace *all* placeholder YouTube links with the real URL.
4. Finish the `Credits-and-Citations` attribution table, giving true usernames, original links, and **line-highlighted links** to borrowed code in your repo.
5. Run fresh Quartus compilation and timing analysis against the exact submission sources; update results if available. Do not erase negative slack in the saved snapshot.
6. Open the **public GitHub Wiki URL** in an incognito browser to verify that the actual report, diagrams, video links, and images render without signing in.
7. Submit the main GitHub repository link and its Wiki Home URL as instructed by your professor.

## Links to official instructions

- GitHub repository creation: https://docs.github.com/en/repositories/creating-and-managing-repositories/creating-a-new-repository
- Adding files: https://docs.github.com/en/repositories/working-with-files/managing-files/adding-a-file-to-a-repository
- Wiki creation/editing: https://docs.github.com/en/communities/documenting-your-project-with-wikis/adding-or-editing-wiki-pages
- Wiki images: https://docs.github.com/en/communities/documenting-your-project-with-wikis/editing-wiki-content
