/* elf.c - byte-level ELF64 inspection helpers. */

#include "famine.h"

#include <string.h>

/* memmem(3) reimplemented to avoid depending on _GNU_SOURCE. */
static const void	*famine_memmem(const void *haystack, size_t hlen,
				const void *needle, size_t nlen)
{
	const unsigned char	*h;
	const unsigned char	*n;
	size_t				i;

	if (nlen == 0)
		return (haystack);
	if (hlen < nlen)
		return (NULL);
	h = (const unsigned char *)haystack;
	n = (const unsigned char *)needle;
	i = 0;
	while (i <= hlen - nlen)
	{
		if (h[i] == n[0] && memcmp(h + i, n, nlen) == 0)
			return (h + i);
		i++;
	}
	return (NULL);
}

/* Return 1 if buf is a 64-bit LSB x86_64 ET_EXEC/ET_DYN with a valid phdr. */
int	famine_elf_is_supported(const unsigned char *buf, size_t size)
{
	const Elf64_Ehdr	*ehdr;
	size_t				ph_end;

	if (size < sizeof(Elf64_Ehdr))
		return (0);
	if (buf[EI_MAG0] != ELFMAG0 || buf[EI_MAG1] != ELFMAG1
		|| buf[EI_MAG2] != ELFMAG2 || buf[EI_MAG3] != ELFMAG3)
		return (0);
	if (buf[EI_CLASS] != ELFCLASS64 || buf[EI_DATA] != ELFDATA2LSB)
		return (0);
	ehdr = (const Elf64_Ehdr *)buf;
	if (ehdr->e_machine != EM_X86_64)
		return (0);
	if (ehdr->e_type != ET_EXEC && ehdr->e_type != ET_DYN)
		return (0);
	if (ehdr->e_phentsize != sizeof(Elf64_Phdr) || ehdr->e_phnum == 0)
		return (0);
	if (ehdr->e_phoff == 0 || ehdr->e_phoff > size)
		return (0);
	ph_end = (size_t)ehdr->e_phoff
		+ (size_t)ehdr->e_phnum * sizeof(Elf64_Phdr);
	if (ph_end < ehdr->e_phoff || ph_end > size)
		return (0);
	return (1);
}

/* Return 1 if the signature is already present (idempotency check). */
int	famine_elf_already_signed(const unsigned char *buf, size_t size)
{
	const char	*sig;
	size_t		sig_len;

	sig = FAMINE_SIGNATURE;
	sig_len = strlen(sig);
	if (famine_memmem(buf, size, sig, sig_len) != NULL)
		return (1);
	return (0);
}

/* Locate the first PT_NOTE and the highest PT_LOAD vaddr end. */
int	famine_elf_find_note(const unsigned char *buf, size_t size,
		size_t *note_index, uint64_t *max_vaddr_end)
{
	const Elf64_Ehdr	*ehdr;
	const Elf64_Phdr	*phdrs;
	size_t				i;
	uint64_t			end;
	int					found;

	(void)size;
	ehdr = (const Elf64_Ehdr *)buf;
	phdrs = (const Elf64_Phdr *)(buf + ehdr->e_phoff);
	found = 0;
	*max_vaddr_end = 0;
	i = 0;
	while (i < ehdr->e_phnum)
	{
		if (!found && phdrs[i].p_type == PT_NOTE)
		{
			*note_index = i;
			found = 1;
		}
		if (phdrs[i].p_type == PT_LOAD)
		{
			end = phdrs[i].p_vaddr + phdrs[i].p_memsz;
			if (end > *max_vaddr_end)
				*max_vaddr_end = end;
		}
		i++;
	}
	if (!found)
		return (0);
	return (1);
}
