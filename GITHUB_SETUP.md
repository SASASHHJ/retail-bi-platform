# How to put this on GitHub (5 minutes)

This folder is already a git repository with one commit. You just need to create
an empty repo on GitHub and push.

## Option A — Command line (recommended)

1. On GitHub, click **+ → New repository**. Name it `retail-bi-platform`,
   leave it **empty** (no README/license — this repo already has them), click
   **Create repository**.
2. In a terminal, inside this folder, run (replace YOUR-USERNAME):

   ```bash
   git remote add origin https://github.com/YOUR-USERNAME/retail-bi-platform.git
   git branch -M main
   git push -u origin main
   ```

   When prompted for a password, use a **Personal Access Token**
   (GitHub → Settings → Developer settings → Personal access tokens),
   not your account password.

## Option B — GitHub Desktop (no command line)

1. Install **GitHub Desktop** and sign in.
2. **File → Add local repository…** and select this folder.
3. Click **Publish repository**.

## Option C — Upload via the website

1. Create the empty repo (step 1 above).
2. On the repo page, click **uploading an existing file** and drag the folders in.
   (Note: the web uploader is slower and doesn't keep the git history.)

That's it — your work will be live at `https://github.com/YOUR-USERNAME/retail-bi-platform`.
