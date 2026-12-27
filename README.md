# Packages of MarderLinux

Ready-made packages for [MarderLinuxServer](https://github.com/MarderLinux/MarderLinuxServer) and [MarderLinuxOS](https://github.com/MarderLinux/MarderLinuxDesktop). They are built from the original sources with the recipes in [MarderLinuxServer](https://github.com/MarderLinux/MarderLinuxServer/tree/main/recipes), [MarderLinuxDesktop](https://github.com/MarderLinux/MarderLinuxDesktop/tree/main/recipes) and [MarderLinuxLight](https://github.com/MarderLinux/MarderLinuxLight/tree/main/recipes).

> **Status: early development.** Use them for tests, not for data you cannot lose.

You do not need to download anything here by hand. emperor does it:

```sh
sudo emperor update
sudo emperor install nginx
```

KDE Plasma is one package that brings everything it needs: `sudo emperor install marder-plasma`

[Programs](https://github.com/MarderLinux/MarderLinuxServer/blob/main/docs/programs/README.md) has short pages that explain how to start and set up the most important ones.

## Channels

| Release | For |
| --- | --- |
| `rolling-x86_64` | New versions as soon as they are built and tested |
| `stable-x86_64` | Fewer, longer-tested updates |

GitHub allows 1000 files in one release. The other packages are in `rolling-x86_64-2`, `stable-x86_64-2` and so on. emperor looks there by itself since 1.0-19. If an older one says that it cannot fetch a package, update it first: `sudo emperor update && sudo emperor install emperor`

`emperor channel` shows and changes the channel. The setting in `/etc/emperor/emperor.conf` is:

```
server=https://github.com/MarderLinux/packages/releases/download/{channel}-{arch}
```

## Why you can trust a package

- The list of all packages is signed. emperor only accepts it with one of the keys in `/etc/emperor/keys`.
- The list contains the SHA-256 checksum of every package, and emperor checks it before it installs anything.
- Before new packages appear here, `receive.sh` checks the same things again. A published file never changes its content.

You can check the signature of the list yourself with OpenSSL 3:

```sh
address=https://github.com/MarderLinux/packages/releases/download/rolling-x86_64
curl -LO $address/index -LO $address/index.sig
curl -LO https://raw.githubusercontent.com/MarderLinux/packages/main/keys/marder.pem
openssl pkeyutl -verify -rawin -pubin -inkey marder.pem -in index -sigfile index.sig
```

The public keys are in [keys](keys). The private key is not on GitHub.

## For maintainers

`prepare.sh` collects what is not online yet from a [signed repository](https://github.com/MarderLinux/MarderLinuxServer/blob/main/docs/repositories.md). The result is pushed to the branch `incoming`:

```sh
./prepare.sh rolling delivery
cd delivery
git init -b incoming
git add -A
git commit -m "New packages"
git push https://github.com/MarderLinux/packages incoming
```

GitHub refuses very large pushes. Push a big delivery to another branch in several commits of about 60 MB, and create `incoming` from it at the end.

The workflow checks everything, uploads the packages and puts the new index online last. Then it removes the branch.

## Licenses and sources

Every package keeps the license of its software, see `/usr/share/licenses` on an installed system. The recipe of a package names the address and the checksum of its source. The exact source archives are in the releases `sources`, `sources-2` and so on. The workflow *Sources* fetches them from the original addresses and compares the checksums. It starts when the file `recipes` names the commits that the published packages were built from, one line for each of the three repositories.

Packages whose name begins with `firmware-` and `linux-firmware` contain firmware that is not free software. It may be passed on, but not changed.
