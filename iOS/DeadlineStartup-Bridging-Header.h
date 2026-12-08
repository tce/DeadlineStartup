#include <libxml/xmlmemory.h>

static inline void DeadlineStartupFreeXMLString(void *value) {
    xmlFree(value);
}
