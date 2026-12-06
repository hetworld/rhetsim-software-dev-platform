SDK_ROOT ?= $(abspath $(CURDIR)/../..)
MUSL_GCC = $(SDK_ROOT)/toolchain/sysroot/bin/musl-gcc
CC = $(MUSL_GCC)
CFLAGS ?= -march=rv64ima -mabi=lp64 -O2 -static
OUT ?= hello

.PHONY: all clean

all: $(OUT)

$(OUT): main.c
	$(CC) $(CFLAGS) -o $@ $<

clean:
	rm -f hello $(OUT)
