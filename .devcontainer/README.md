# Dev containers for toolkit

Opening this folder in VS Code or Cursor offers to reopen it in a container.
The container supplies the toolchain, so the host's own GNAT and Alire installs
do not matter.

## Default: Ada work (devops)

`.devcontainer/devcontainer.json` uses `ghcr.io/rajasrinivasan/devops:main`,
the same image as `.github/workflows/devops.yaml`. When the container is
created, `postCreateCommand` selects `gnat_native` and `gprbuild`, because the
image starts with `gnat_arm_elf` selected, and then builds `adalib`. The
examples import the `adalib` configuration that this build writes.

The image's `CMD` is `sshd`, so the configuration sets `overrideCommand: true`.

Two named volumes keep the Alire crate cache between container rebuilds:
`toolkit-alire-releases` and `toolkit-alire-builds`, mounted on the `releases`
and `builds` directories under `/root/.local/share/alire`. The preinstalled
toolchains live beside them in `/root/.local/share/alire/toolchains` and are
not covered by a volume, so they stay visible.

After the container is ready:

```sh
cd adalib && alr --non-interactive build
python3 utilities/buildall.py
cd examples && bash build.sh
```

## Optional: docs (docops)

`.devcontainer/docs/devcontainer.json` uses `ghcr.io/rajasrinivasan/docops:latest`,
which has Quarto. Run "Dev Containers: Reopen in Container" and pick
"toolkit (docops)".

## Apple Silicon Macs

`ghcr.io/rajasrinivasan/devops:main` is published for `linux/amd64` only, so an
Apple Silicon Mac runs it under emulation, which is slower. A native
`linux/arm64` image needs a multi-arch build in the devops image repository.
