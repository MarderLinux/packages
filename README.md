# Packages of MothLinuxServer and Moth OS

Ready-made packages for [MothLinuxServer](https://github.com/MothLinuxServer/MothLinuxServer). They are built from the original sources with the [recipes](https://github.com/MothLinuxServer/MothLinuxServer/tree/main/recipes) of the project.

> **Status: early development.** Use them for tests, not for data you cannot lose.

You do not need to download anything here by hand. emperor does it:

```sh
sudo emperor update
sudo emperor install nginx
```

## Channels

| Release | For |
| --- | --- |
| `rolling-x86_64` | New versions as soon as they are built and tested |
| `stable-x86_64` | Fewer, longer-tested updates |

`emperor channel` shows and changes the channel. The setting in `/etc/emperor/emperor.conf` is:

```
server=https://github.com/MothLinuxServer/packages/releases/download/{channel}-{arch}
```

## Why you can trust a package

- The list of all packages is signed. emperor only accepts it with one of the keys in `/etc/emperor/keys`.
- The list contains the SHA-256 checksum of every package, and emperor checks it before it installs anything.
- Before new packages appear here, `receive.sh` checks the same things again. A published file never changes its content.

The public keys are in [keys](keys). The private key is not on GitHub.

## For maintainers

`prepare.sh` collects what is not online yet from a [signed repository](https://github.com/MothLinuxServer/MothLinuxServer/blob/main/docs/repositories.md). The result is pushed to the branch `incoming`:

```sh
./prepare.sh rolling delivery
cd delivery
git init -b incoming
git add -A
git commit -m "New packages"
git push https://github.com/MothLinuxServer/packages incoming
```

The workflow checks everything, uploads the packages and puts the new index online last. Then it removes the branch.

## Licenses and sources

Every package keeps the license of its software, see `/usr/share/licenses` on an installed system. The recipe of a package names the address and the checksum of its source. The exact source archives are in the release `sources`.

Packages whose name begins with `firmware-` and `linux-firmware` contain firmware that is not free software. It may be passed on, but not changed.
