# Hello scenario

Cross-compile a static rv64ima/lp64 program against the SDK's sysroot:

```bash
make -C scenarios/hello CC="$PWD/toolchain/sysroot/bin/musl-gcc" SDK_ROOT="$PWD"
```

The local loop boots it by prepending an init overlay:

```sh
#!/bin/sh
/hello
echo RHETSIM_SCENARIO_OK
poweroff -f
```

The simulator's SiFive test finisher logs `guest poweroff requested` and the
run exits cleanly.

Kernel and initramfs are built from the env pins; the SDK itself does not ship
prebuilt images.
