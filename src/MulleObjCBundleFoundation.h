#import "import.h"

#include <stdint.h>

/*
 *  (c) <|YEAR|> nat <|ORGANIZATION|>
 *
 *  version:  major, minor, patch
 */
#define MULLE_OBJC_BUNDLE_FOUNDATION_VERSION  ((0UL << 20) | (7 << 8) | 56)


static inline unsigned int   MulleObjCBundleFoundation_get_version_major( void)
{
   return( MULLE_OBJC_BUNDLE_FOUNDATION_VERSION >> 20);
}


static inline unsigned int   MulleObjCBundleFoundation_get_version_minor( void)
{
   return( (MULLE_OBJC_BUNDLE_FOUNDATION_VERSION >> 8) & 0xFFF);
}


static inline unsigned int   MulleObjCBundleFoundation_get_version_patch( void)
{
   return( MULLE_OBJC_BUNDLE_FOUNDATION_VERSION & 0xFF);
}


MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL
uint32_t   MulleObjCBundleFoundation_get_version( void);

/*
   Add your library headers here for exposure to library
   consumers.
*/
#import "MulleBundle.h"
