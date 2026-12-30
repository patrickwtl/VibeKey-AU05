#ifndef VIBE_INPUT_DEVICE_H
#define VIBE_INPUT_DEVICE_H
enum Kind { OTHER, AU05, BUILTIN };
int check_pair(enum Kind *selected);
int select_input(enum Kind want, int automatic);
#endif
