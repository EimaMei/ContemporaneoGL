ODIN := odin

EXAMPLE := simple

RELEASE_MODE = 0
ifeq ($(RELEASE_MODE),1)
    RELEASE_MODE := 1
else ifeq ($(RELEASE_MODE),release)
    RELEASE_MODE := 1
endif

FLAGS_COMMON = -vet-semicolon -vet-cast -vet-unused-imports -collection:RGFW=RGFW
ifeq ($(RELEASE_MODE),1)
	FLAGS_REL := -o:speed -integer-division-by-zero:zero -source-code-locations:none
else
	FLAGS_REL := -o:none -integer-division-by-zero:trap -debug
endif


all:
	$(ODIN) run $(EXAMPLE) $(FLAGS_COMMON) $(FLAGS_REL)