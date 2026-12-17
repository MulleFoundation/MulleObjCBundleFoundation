//
//  MulleBundle-Private.h
//  MulleObjCBundleFoundation
//
//  Copyright (c) 2026 Nat! - Mulle kybernetiK.
//  All rights reserved.
//
//
//  Redistribution and use in source and binary forms, with or without
//  modification, are permitted provided that the following conditions are met:
//
//  Redistributions of source code must retain the above copyright notice, this
//  list of conditions and the following disclaimer.
//
//  Redistributions in binary form must reproduce the above copyright notice,
//  this list of conditions and the following disclaimer in the documentation
//  and/or other materials provided with the distribution.
//
//  Neither the name of Mulle kybernetiK nor the names of its contributors
//  may be used to endorse or promote products derived from this software
//  without specific prior written permission.
//
//  THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
//  AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
//  IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
//  ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE
//  LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
//  CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
//  SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
//  INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
//  CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
//  ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
//  POSSIBILITY OF SUCH DAMAGE.
//
#import "MulleBundle.h"

#import <MulleObjC/MulleObjCAllocation.h>

#include <stdint.h>
#include <stdlib.h>
#include <string.h>


//
// Autoreleased UTF-8 duplicate (valid until the pool drains, do not free).
//
static inline char   *MulleBundleStrdupUTF8String( char *s)
{
   size_t   len;
   char     *copy;

   if( ! s)
      return( NULL);

   len  = strlen( s);
   copy = MulleObjCCallocAutoreleased( len + 1, sizeof( char));
   memcpy( copy, s, len + 1);
   return( copy);
}


//
// Owned (malloc'd) UTF-8 duplicate, used for ivars, freed with free().
//
static inline char   *MulleBundleOwnedStrdupUTF8String( char *s)
{
   size_t   len;
   char     *copy;

   if( ! s)
      return( NULL);

   len  = strlen( s);
   copy = malloc( len + 1);
   if( copy)
      memcpy( copy, s, len + 1);
   return( copy);
}


// Shared path helpers (autoreleased results)
MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL
char   *MulleBundlePathJoinUTF8String( char *a, char *b);
MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL
char   *MulleBundlePathAppendExtensionUTF8String( char *name, char *extension);
MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL
char   *MulleBundlePathDeleteLastComponentUTF8String( char *path);
MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL
char   *MulleBundlePathDeleteExtensionUTF8String( char *path);
MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL
char   *MulleBundlePathLastComponentUTF8String( char *path);

MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL
BOOL   MulleBundleIsDirectory( char *path);
MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL
BOOL   MulleBundleIsReadableFile( char *path);


//
// Description of a loaded shared library (an image in the process).
// The path is an owned (malloc'd) UTF-8 string. Free the whole array with
// MulleBundleFreeLoadedImageList.
//
struct _MulleBundleImage
{
   char        *pathUTF8String;
   void        *start;
   void        *end;
};


//
// Return the list of loaded images for the current process. The result is
// an owned (malloc'd) array, terminated by an entry with pathUTF8String NULL.
// Returns NULL if enumeration is not supported on this platform.
// Free with MulleBundleFreeLoadedImageList.
//
MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL
struct _MulleBundleImage   *MulleBundleCopyLoadedImageList( void);
MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL
void   MulleBundleFreeLoadedImageList( struct _MulleBundleImage *images);


@interface MulleBundle( Private)

- (void) _setStartAddress:(void *) start
                     end:(void *) end;

@end
