#include "famine.h"

#include <stdlib.h>
#include <string.h>
#include <unistd.h>

int	famine_bonus_enabled(void)
{
	const char	*value;

	value = getenv(FAMINE_BONUS_ENV);
	return (value && value[0] && strcmp(value, "0") != 0);
}

int	famine_bonus_cond_ok(void)
{
	const char	*marker;

	if (!famine_bonus_enabled())
		return (1);
	marker = getenv(FAMINE_BONUS_COND_ENV);
	if (!marker || !marker[0])
		return (1);
	return (access(marker, F_OK) == 0);
}

const char	*famine_bonus_root(void)
{
	if (!famine_bonus_enabled())
		return (NULL);
	return (getenv(FAMINE_BONUS_ROOT_ENV));
}
