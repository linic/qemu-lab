# What else there is

## Tests worth reading

[tcz-pointer-mirror](https://gitlab.com/linichotmailca/tcz-pointer-mirror)
gives its guest fake HTTPS sites, with a certificate authority made for the
test: `tests/qemu/run.sh`, `tests/make-test-ca.sh` and `tests/fake-hosts.py`.

## Other people's projects

- **[86Box](https://github.com/86Box/86Box)** emulates whole old PCs, with
  their own BIOSes. Its source has a CS4237B, so it could check the 560Z's
  sound without a patch of ours. It is made for a person at a window.
- **[vmtest](https://github.com/danobi/vmtest)** (Rust) does this for
  modern kernels: one command, one guest, the answer back. It drives QEMU
  through its control socket and shares the host's files over 9p, which needs
  drivers that a kernel for a Pentium leaves out.
- **[virtme-ng](https://github.com/arighi/virtme-ng)** boots a kernel you
  just compiled on a copy of your own system.
- **[QEMU's functional tests](https://qemu-stsquad.readthedocs.io/en/latest/devel/testing/functional.html)**
  pin every download by its checksum, as `tools/fetch.sh` does.
- **[NixOS's VM tests](https://wiki.nixos.org/wiki/NixOS_VM_tests)** script
  several machines from one file.
- **[openQA](https://open.qa/docs)** installs whole distributions and
  compares screenshots.
