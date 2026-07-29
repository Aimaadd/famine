#include "famine.h"

#include <string.h>

static int	elf_magic_ok(const unsigned char *buf, size_t size)
{
	if (size < EI_NIDENT)
		return (0);
	if (buf[EI_MAG0] != ELFMAG0 || buf[EI_MAG1] != ELFMAG1
		|| buf[EI_MAG2] != ELFMAG2 || buf[EI_MAG3] != ELFMAG3)
		return (0);
	if (buf[EI_DATA] != ELFDATA2LSB || buf[EI_VERSION] != EV_CURRENT)
		return (0);
	return (1);
}

static int	elf64_header_ok(const Elf64_Ehdr *eh, size_t size)
{
	if (eh->e_ident[EI_CLASS] != ELFCLASS64)
		return (0);
	if (eh->e_version != EV_CURRENT || eh->e_ehsize != sizeof(*eh))
		return (0);
	if (eh->e_phentsize != sizeof(Elf64_Phdr) || eh->e_phnum == 0)
		return (0);
	if ((size_t)eh->e_phoff > size
		|| (size_t)eh->e_phnum > (size - eh->e_phoff) / sizeof(Elf64_Phdr))
		return (0);
	if (eh->e_machine != EM_X86_64)
		return (0);
	if (eh->e_type != ET_EXEC && eh->e_type != ET_DYN)
		return (0);
	return (1);
}

static int	elf32_header_ok(const Elf32_Ehdr *eh, size_t size)
{
	if (eh->e_ident[EI_CLASS] != ELFCLASS32)
		return (0);
	if (eh->e_version != EV_CURRENT || eh->e_ehsize != sizeof(*eh))
		return (0);
	if (eh->e_phentsize != sizeof(Elf32_Phdr) || eh->e_phnum == 0)
		return (0);
	if ((size_t)eh->e_phoff > size
		|| (size_t)eh->e_phnum > (size - eh->e_phoff) / sizeof(Elf32_Phdr))
		return (0);
	if (eh->e_machine != EM_386)
		return (0);
	if (eh->e_type != ET_EXEC && eh->e_type != ET_DYN)
		return (0);
	return (1);
}

int	famine_elf64_is_supported(const unsigned char *buf, size_t size)
{
	Elf64_Ehdr	eh;

	if (!elf_magic_ok(buf, size))
		return (0);
	memcpy(&eh, buf, sizeof(eh));
	return (elf64_header_ok(&eh, size));
}

int	famine_elf64_already_signed(const unsigned char *buf, size_t size)
{
	if (!size)
		return (0);
	return (memmem(buf, size, FAMINE_SIGNATURE, FAMINE_SIGNATURE_LEN) != NULL);
}

int	famine_elf64_find_note(const unsigned char *buf, size_t size,
			size_t *note_index, uint64_t *max_vaddr_end)
{
	Elf64_Ehdr	eh;
	Elf64_Phdr	ph;
	size_t		i;
	uint64_t	high;

	if (!elf_magic_ok(buf, size))
		return (0);
	memcpy(&eh, buf, sizeof(eh));
	if (!elf64_header_ok(&eh, size))
		return (0);
	high = 0;
	i = 0;
	while (i < eh.e_phnum)
	{
		memcpy(&ph, buf + eh.e_phoff + i * sizeof(ph), sizeof(ph));
		if (ph.p_type == PT_LOAD)
		{
			uint64_t	end;

			if (ph.p_offset + ph.p_filesz > size)
				return (0);
			end = ph.p_vaddr + ph.p_memsz;
			if (end > high)
				high = end;
		}
		i++;
	}
	if (high == 0)
		return (0);
	i = 0;
	while (i < eh.e_phnum)
	{
		memcpy(&ph, buf + eh.e_phoff + i * sizeof(ph), sizeof(ph));
		if (ph.p_type == PT_NOTE)
		{
			if (note_index)
				*note_index = i;
			if (max_vaddr_end)
				*max_vaddr_end = high;
			return (1);
		}
		i++;
	}
	return (0);
}

int	famine_elf32_is_supported(const unsigned char *buf, size_t size)
{
	Elf32_Ehdr	eh;

	if (!elf_magic_ok(buf, size))
		return (0);
	memcpy(&eh, buf, sizeof(eh));
	return (elf32_header_ok(&eh, size));
}

int	famine_elf32_already_signed(const unsigned char *buf, size_t size)
{
	if (!size)
		return (0);
	return (memmem(buf, size, FAMINE_SIGNATURE, FAMINE_SIGNATURE_LEN) != NULL);
}

int	famine_elf32_find_note(const unsigned char *buf, size_t size,
			size_t *note_index, uint32_t *max_vaddr_end)
{
	Elf32_Ehdr	eh;
	Elf32_Phdr	ph;
	size_t		i;
	uint32_t	high;

	if (!elf_magic_ok(buf, size))
		return (0);
	memcpy(&eh, buf, sizeof(eh));
	if (!elf32_header_ok(&eh, size))
		return (0);
	high = 0;
	i = 0;
	while (i < eh.e_phnum)
	{
		memcpy(&ph, buf + eh.e_phoff + i * sizeof(ph), sizeof(ph));
		if (ph.p_type == PT_LOAD)
		{
			uint32_t	end;

			if ((uint64_t)ph.p_offset + ph.p_filesz > size)
				return (0);
			end = ph.p_vaddr + ph.p_memsz;
			if (end > high)
				high = end;
		}
		i++;
	}
	if (high == 0)
		return (0);
	i = 0;
	while (i < eh.e_phnum)
	{
		memcpy(&ph, buf + eh.e_phoff + i * sizeof(ph), sizeof(ph));
		if (ph.p_type == PT_NOTE)
		{
			if (note_index)
				*note_index = i;
			if (max_vaddr_end)
				*max_vaddr_end = high;
			return (1);
		}
		i++;
	}
	return (0);
}
