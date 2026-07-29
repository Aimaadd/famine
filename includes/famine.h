#ifndef FAMINE_H
# define FAMINE_H

# include <stddef.h>
# include <stdint.h>
# include <sys/types.h>

# define FAMINE_SIGNATURE "Famine version 1.0 (c)oded by abentaye"
# define FAMINE_SIGNATURE_LEN (sizeof(FAMINE_SIGNATURE) - 1)

# define FAMINE_BONUS_ENV "FAMINE_BONUS"
# define FAMINE_BONUS_COND_ENV "FAMINE_BONUS_COND"
# define FAMINE_BONUS_ROOT_ENV "FAMINE_BONUS_ROOT"

# define FAMINE_PAGE_SIZE 0x1000ULL
# define FAMINE_VADDR_GAP 0x1000000ULL

# define EI_MAG0 0
# define EI_MAG1 1
# define EI_MAG2 2
# define EI_MAG3 3
# define EI_CLASS 4
# define EI_DATA 5
# define EI_VERSION 6
# define EI_NIDENT 16

# define ELFMAG0 0x7f
# define ELFMAG1 'E'
# define ELFMAG2 'L'
# define ELFMAG3 'F'

# define ELFCLASSNONE 0
# define ELFCLASS32 1
# define ELFCLASS64 2

# define ELFDATA2LSB 1
# define EV_CURRENT 1

# define ET_NONE 0
# define ET_REL 1
# define ET_EXEC 2
# define ET_DYN 3
# define ET_CORE 4

# define EM_386 3
# define EM_X86_64 62

# define PT_NULL 0
# define PT_LOAD 1
# define PT_DYNAMIC 2
# define PT_INTERP 3
# define PT_NOTE 4
# define PT_SHLIB 5
# define PT_PHDR 6
# define PT_TLS 7

# define PF_X 0x1
# define PF_W 0x2
# define PF_R 0x4

typedef uint16_t Elf32_Half;
typedef uint32_t Elf32_Word;
typedef int32_t Elf32_Sword;
typedef uint64_t Elf32_Xword;
typedef int64_t Elf32_Sxword;
typedef uint32_t Elf32_Addr;
typedef uint32_t Elf32_Off;

typedef struct
{
	unsigned char e_ident[EI_NIDENT];
	Elf32_Half e_type;
	Elf32_Half e_machine;
	Elf32_Word e_version;
	Elf32_Addr e_entry;
	Elf32_Off e_phoff;
	Elf32_Off e_shoff;
	Elf32_Word e_flags;
	Elf32_Half e_ehsize;
	Elf32_Half e_phentsize;
	Elf32_Half e_phnum;
	Elf32_Half e_shentsize;
	Elf32_Half e_shnum;
	Elf32_Half e_shstrndx;
} Elf32_Ehdr;

typedef struct
{
	Elf32_Word p_type;
	Elf32_Off p_offset;
	Elf32_Addr p_vaddr;
	Elf32_Addr p_paddr;
	Elf32_Word p_filesz;
	Elf32_Word p_memsz;
	Elf32_Word p_flags;
	Elf32_Word p_align;
} Elf32_Phdr;

typedef uint16_t Elf64_Half;
typedef uint32_t Elf64_Word;
typedef int32_t Elf64_Sword;
typedef uint64_t Elf64_Xword;
typedef int64_t Elf64_Sxword;
typedef uint64_t Elf64_Addr;
typedef uint64_t Elf64_Off;

typedef struct
{
	unsigned char e_ident[EI_NIDENT];
	Elf64_Half e_type;
	Elf64_Half e_machine;
	Elf64_Word e_version;
	Elf64_Addr e_entry;
	Elf64_Off e_phoff;
	Elf64_Off e_shoff;
	Elf64_Word e_flags;
	Elf64_Half e_ehsize;
	Elf64_Half e_phentsize;
	Elf64_Half e_phnum;
	Elf64_Half e_shentsize;
	Elf64_Half e_shnum;
	Elf64_Half e_shstrndx;
} Elf64_Ehdr;

typedef struct
{
	Elf64_Word p_type;
	Elf64_Word p_flags;
	Elf64_Off p_offset;
	Elf64_Addr p_vaddr;
	Elf64_Addr p_paddr;
	Elf64_Xword p_filesz;
	Elf64_Xword p_memsz;
	Elf64_Xword p_align;
} Elf64_Phdr;

int		famine_bonus_enabled(void);
int		famine_bonus_cond_ok(void);
const char	*famine_bonus_root(void);

int		famine_elf64_is_supported(const unsigned char *buf, size_t size);
int		famine_elf64_already_signed(const unsigned char *buf, size_t size);
int		famine_elf64_find_note(const unsigned char *buf, size_t size,
			size_t *note_index, uint64_t *max_vaddr_end);

int		famine_elf32_is_supported(const unsigned char *buf, size_t size);
int		famine_elf32_already_signed(const unsigned char *buf, size_t size);
int		famine_elf32_find_note(const unsigned char *buf, size_t size,
			size_t *note_index, uint32_t *max_vaddr_end);

int		famine_infect_at(int dirfd, const char *name);

#endif
