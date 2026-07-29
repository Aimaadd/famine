# Famine

42 / Post-Cursus / UNIX. First part of a four-part series on ELF
instrumentation. This part: parse a 64-bit ELF on disk, repurpose a
`PT_NOTE` program-header entry into an extra `PT_LOAD` segment, append
a tiny payload (a `jmp rel32` back to the original entry point plus
the project signature), and rewire `e_entry` so the host binary still
runs but now also carries our ASCII signature.

Subsequent parts (Pestilence, War, Death) layer anti-analysis,
instruction-level code variation and instruction-level rewriting on
top of this same instrumentation primitive.

## What the program does

- Walks `/tmp/test` and `/tmp/test2` and only those two directories
  (subject IV).
- For every regular file that smells like an ELF64 x86_64 executable
  (`ET_EXEC` or `ET_DYN`, `EM_X86_64`, `ELFCLASS64`, `ELFDATA2LSB`),
  it tries to inject the signature.
- Idempotent: if the file already contains the exact signature
  string, it is left untouched.
- Silent: no stdout, no stderr, no log file, no non-zero exit. Every
  error path is swallowed and `main()` returns 0.

Signature:

```
Famine version 1.0 (c)oded by abentaye
```

Verifiable after a successful pass with:

```
strings /tmp/test/sample | grep 'Famine version 1.0'
```

## ELF64 in 30 seconds

An ELF file is laid out as:

```
+--------------------+   offset 0
|     Elf64_Ehdr     |  - 64 bytes; identifies the file, points at
+--------------------+    e_phoff (phdr table) and e_shoff (shdr).
|     Elf64_Phdr[]   |  - "program headers": what the *loader* uses
+--------------------+    at runtime. n entries, each e_phentsize big.
|     ... data ...   |
+--------------------+
|     Elf64_Shdr[]   |  - "section headers": what *linkers/debuggers*
+--------------------+    use. Irrelevant to the kernel.
```

The kernel only cares about the `Phdr` entries of type `PT_LOAD`; each
of those describes a contiguous region of the file that should be
mapped into the process address space with given permissions. Anything
not covered by a `PT_LOAD` segment is invisible at runtime.

`PT_NOTE` segments carry vendor metadata such as build IDs and ABI
tags. For this coursework technique, one such program-header entry is
repurposed while the note bytes themselves remain in the file.

## The PT_NOTE -> PT_LOAD trick

Silvio Cesare, "Unix ELF Parasites and Virus" (1998). The recipe used
in `srcs/inject.c`:

1. Pick any `PT_NOTE` entry in the program-header table.
2. Rewrite that entry in place:
   - `p_type   = PT_LOAD`
   - `p_flags  = PF_R | PF_X`
   - `p_offset = old_file_size`           (we'll append the payload)
   - `p_vaddr  = high_vaddr_above_image`  (see below)
   - `p_paddr  = p_vaddr`
   - `p_filesz = payload_size`
   - `p_memsz  = payload_size`
   - `p_align  = 0x1000`                  (Linux page size)
3. Append the payload bytes at end-of-file.
4. Rewrite `Ehdr.e_entry` to point at the new vaddr.

Two non-obvious constraints:

- **vaddr / offset congruence**: the kernel rejects a `PT_LOAD` whose
  `(p_vaddr - p_offset) % p_align != 0`. We satisfy this by keeping
  the low 12 bits of `p_vaddr` equal to the low 12 bits of `p_offset`.
- **vaddr above the image**: we take the highest `p_vaddr + p_memsz`
  across the existing `PT_LOAD` entries, add a 16 MiB gap, and round
  to a page. That dodges any heap / mmap region the dynamic loader
  may want to lay down right after the image, while staying well
  inside a signed 32-bit displacement from `e_entry`.

## The payload

44 bytes total: a 5-byte `jmp rel32` stub that returns control to
the original `e_entry`, followed by the 38-byte ASCII signature and
its terminating NUL byte (`5 + 38 + 1 = 44`).

```
+0   E9 rr rr rr rr               ; jmp rel32 -> original e_entry
+5   "Famine version 1.0 (c)oded by abentaye"
+43  00                            ; NUL terminator
```

We use `jmp rel32` rather than the more common `mov rax, imm64 / jmp
rax` so the encoding is identical for `ET_EXEC` and `ET_DYN` (PIE).
Both the stub and the original entry receive the same load base at
runtime; the relative offset embedded in the file is independent of
where the loader maps the image.

`e_entry` becomes the address of the stub (start of the new segment),
so the kernel transfers control to us first, we jump straight back to
the original entry, and the host program runs as before.

## Idempotency

Before infecting anything we read the whole file into memory and
`memmem` it for the literal signature. Any hit means a previous pass
already ran and we leave the file alone. This is the cheapest
possible idempotency check; it also happens to be exactly the same
check the subject text grades against (`strings ... | grep ...`).

## Directory walk

Each hard-coded directory is opened with `O_DIRECTORY | O_NOFOLLOW`,
then walked through its pinned descriptor. Entries are inspected and
opened with `fstatat(AT_SYMLINK_NOFOLLOW)` and `openat(O_NOFOLLOW)`;
directory and entry symlinks are never followed. No recursion: we
deliberately stay one level deep so the spread cannot escape the two
playground directories.

The injector locks and snapshots the source inode, writes the complete
result to an exclusive same-directory temporary file, syncs it, and
commits with an atomic `renameat2(RENAME_EXCHANGE)`. The exchanged old
inode is identity-checked before removal; a mismatch is exchanged back.
Short writes, `EFBIG`, `ENOSPC`, replacement races, and malformed size
arithmetic therefore leave the original pathname intact. Ordinary mode
bits and ownership are retained, while setuid/setgid are deliberately
cleared because the executable content changed.

## Layout

```
famine/
  README.md            this file
  Makefile             gcc -Wall -Wextra -Werror -O2 -std=c11
  Famine               built binary (root of project)
  includes/famine.h    shared ELF64 structs + signature + prototypes
  srcs/main.c          entry / directory walker
  srcs/elf.c           header validation, signature scan, phdr lookup
  srcs/inject.c        PT_NOTE -> PT_LOAD + payload append + e_entry fix
  tests/prepare.sh     creates disposable PIE, ET_EXEC and skip fixtures
  tests/run.sh         runs ./Famine and asserts every observable side effect
  tests/teardown.sh    removes only marked coursework fixture directories
```

## Build & test

Linux x86_64 only. On other hosts, use the `linux/amd64` Docker
workflow below.

```
make                          # builds Famine, no warnings
make test                     # isolated acceptance test + automatic cleanup
valgrind --error-exitcode=1 --leak-check=full ./Famine
```

## Docker

The project targets 64-bit Linux, so on macOS (Apple Silicon or Intel)
the easiest reproducible environment is a `linux/amd64` container. The
image is Debian bookworm with `build-essential`, `binutils` and `file`.

```
make docker-build             # build the linux/amd64 image
make docker-test              # build + run tests/run.sh in the container
make docker-shell             # build + interactive shell (tree bind-mounted)
```

Equivalent raw Docker / Compose commands:

```
docker build --platform=linux/amd64 -t famine .
docker run  --rm  --platform=linux/amd64 famine            # runs tests/run.sh
docker run  --rm -it --platform=linux/amd64 famine bash    # shell

docker compose build
docker compose run --rm test                               # tests/run.sh
docker compose run --rm dev                                # shell, tree mounted at /famine
```

`make docker-shell` and the `dev` compose service bind-mount the working
tree at `/famine`, so you can edit on the host and re-run `make && bash
tests/run.sh` inside the container without rebuilding the image.

## Constraints honoured

- No `libelf`, `libbfd`, `capstone`, `lief`, `pwntools`. ELF parsing
  is byte-level in `srcs/elf.c`. The `<elf.h>` system header is also
  *not* included; the few structs we need are declared in
  `includes/famine.h`.
- Only `/tmp/test` and `/tmp/test2` are ever opened. The injector
  never recurses unless `FAMINE_BONUS=1`; the walker has the two paths
  hard-coded and refuses top-level directory symlinks.
- 64-bit ELF mandatory; 32-bit i386 ELF supported as a bonus target.
- Silent: every error path returns 0 from `main()`.
- Idempotent: signature scan before patching.
- Each infected binary keeps working. The stub chains back to
  `e_entry` before any other instruction runs.

## Bonuses

Bonuses are gated behind `FAMINE_BONUS=1` where they would change mandatory
behaviour (recursion, plain-text infection, optional root tree). ELF32 i386
infection is always active for valid 32-bit targets.

| Bonus | Implementation |
| --- | --- |
| 32-bit ELF infection | `famine_elf32_*` + `infect_buffer32()` for i386 ET_EXEC/ET_DYN |
| Recursive directories | When `FAMINE_BONUS=1`, walk subdirectories under `/tmp/test` and `/tmp/test2` |
| Root-tree infection | When `FAMINE_BONUS_ROOT` is set (with `FAMINE_BONUS=1`), recursively infect that tree |
| Non-binary files | When `FAMINE_BONUS=1`, append the signature to non-ELF regular files |
| Conditional launch | When `FAMINE_BONUS_COND` points to a file, infection runs only if it exists |
| Packing | `make pack` produces `Famine.packed` via UPX (`upx` in Docker) |

Run bonus tests:

```bash
make docker-bonus-test
# or locally inside the container:
FAMINE_BONUS=1 FAMINE_BONUS_COND=/tmp/.famine-armed \
  FAMINE_BONUS_ROOT=/tmp/famine-bonus-root ./Famine
```

Mandatory acceptance (`make docker-test`) never sets `FAMINE_BONUS`, so nested
plain files and non-ELF targets stay untouched.
