# Run the MkDocs viewer

Put the files you want to browse in `~/html`. With Docker running, start the viewer on Linux or macOS.

```sh
mkdir -p "$HOME/html"
docker pull ghcr.io/matthewwen/dev-setup-mkdocs:latest
docker run -d --name dev-setup-mkdocs --restart unless-stopped \
  -p 127.0.0.1:8120:80 \
  --mount "type=bind,source=$(cd "$HOME/html" && pwd -P),target=/data/html,readonly" \
  --mount type=volume,source=dev-setup-mkdocs-review,target=/var/lib/md-review \
  --mount type=volume,source=dev-setup-mkdocs-data,target=/var/lib/nginx-explorer \
  -e HTML_ROOT=/data/html -e MD_REVIEW_DIR=/var/lib/md-review \
  -e "VIEWER_UID=$(id -u)" -e "VIEWER_GID=$(id -g)" \
  ghcr.io/matthewwen/dev-setup-mkdocs:latest
```

Open [the viewer](http://localhost:8120). For symlinks that point outside the mounted directory, bind-mount their targets at the paths the links resolve to inside the container.

## Build locally

From the repository root, run `docker build -f dockerfiles/Mkdocs.dockerfile -t dev-setup-mkdocs:local nginx`. Use `dev-setup-mkdocs:local` as the image in the run command above.

## Publishing

The **MkDocs viewer image** workflow builds Linux AMD64 and ARM64 images on pull requests that change the nginx source, Docker build files, or workflow. On matching pushes to `main`, it publishes `latest` and a run-specific `build-<run-id>-<attempt>` tag to GitHub Container Registry. Run the workflow manually on `main` to rebuild the current revision.

After the first publish, set the `dev-setup-mkdocs` package visibility to **Public** in GitHub Packages so people can pull anonymously.
