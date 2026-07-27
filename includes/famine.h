#ifndef FAMINE_H
# define FAMINE_H

# include <stddef.h>
# include <stdint.h>

/* Exact signature injected into every target (subject IV). */
# define FAMINE_SIGNATURE "Famine version 1.0 (c)oded by abentaye"

/* The only two directories Famine is allowed to touch. */
# define FAMINE_DIR_1 "/tmp/test"
# define FAMINE_DIR_2 "/tmp/test2"

/* Page size: PT_LOAD needs (p_vaddr - p_offset) % p_align == 0. */
# define FAMINE_PAGE_SIZE 0x1000ULL

/* Gap above the image for the injected segment's virtual address. */
# define FAMINE_VADDR_GAP 0x1000000ULL

/* Minimal ELF64 declarations (avoids depending on <elf.h>). */

typedef uint16_t	Elf64_Half;
typedef uint32_t	Elf64_Word;
typedef int32_t		Elf64_Sword;
typedef uint64_t	Elf64_Xword;
typedef int64_t		Elf64_Sxword;
typedef uint64_t	Elf64_Addr;
typedef uint64_t	Elf64_Off;

# define EI_NIDENT 16

typedef struct {
	unsigned char	e_ident[EI_NIDENT];
	Elf64_Half		e_type;
	Elf64_Half		e_machine;
	Elf64_Word		e_version;
	Elf64_Addr		e_entry;
	Elf64_Off		e_phoff;
	Elf64_Off		e_shoff;
	Elf64_Word		e_flags;
	Elf64_Half		e_ehsize;
	Elf64_Half		e_phentsize;
	Elf64_Half		e_phnum;
	Elf64_Half		e_shentsize;
	Elf64_Half		e_shnum;
	Elf64_Half		e_shstrndx;
}	Elf64_Ehdr;

typedef struct {
	Elf64_Word	p_type;
	Elf64_Word	p_flags;
	Elf64_Off	p_offset;
	Elf64_Addr	p_vaddr;
	Elf64_Addr	p_paddr;
	Elf64_Xword	p_filesz;
	Elf64_Xword	p_memsz;
	Elf64_Xword	p_align;
}	Elf64_Phdr;

/* e_ident indices */
# define EI_MAG0	0
# define EI_MAG1	1
# define EI_MAG2	2
# define EI_MAG3	3
# define EI_CLASS	4
# define EI_DATA	5
# define EI_VERSION	6

/* Magic */
# define ELFMAG0	0x7f
# define ELFMAG1	'E'
# define ELFMAG2	'L'
# define ELFMAG3	'F'

/* Class / data */
# define ELFCLASS64		2
# define ELFDATA2LSB	1
# define EV_CURRENT		1

/* e_type */
# define ET_EXEC	2
# define ET_DYN		3

/* e_machine */
# define EM_X86_64	62

/* p_type */
# define PT_NULL	0
# define PT_LOAD	1
# define PT_DYNAMIC	2
# define PT_INTERP	3
# define PT_NOTE	4

/* p_flags */
# define PF_X	0x1
# define PF_W	0x2
# define PF_R	0x4

/* elf.c */
int		famine_elf_is_supported(const unsigned char *buf, size_t size);
int		famine_elf_already_signed(const unsigned char *buf, size_t size);
int		famine_elf_find_note(const unsigned char *buf, size_t size,
			size_t *note_index, uint64_t *max_vaddr_end);

/* inject.c */
int		famine_infect_file(const char *path);

/* main.c */
int		famine_walk_dir(const char *dir);

#endif
