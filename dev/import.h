#pragma once
#include <stdbool.h>
#include <stddef.h>

bool pr4_ready(const char *root);
bool pr4_has_runtime(void);
bool pr4_import_game(const char *root, const char *input, char *message, size_t capacity);
const char *pr4_choose_language(const char *root, int force, int test_mode, const char *language);
