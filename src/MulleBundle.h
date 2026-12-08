//
//  MulleBundle.h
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
#import "import.h"

#include <stddef.h>


//
// MulleBundle is a stripped down, string free (char * only) bundle that can
// locate resources and load shared libraries. It deliberately does not use
// NSString, NSArray or NSDictionary, so it stays usable in game development
// and other size sensitive contexts.
//
// All string parameters and results are UTF-8 C strings. Accessors carry the
// "UTF8String" suffix, so that this API can later be glommed onto NSBundle
// via a category or subclass without clashing with its NSString accessors.
//
@interface MulleBundle : MulleObject
{
   char    *_pathUTF8String;            // bundle root directory
   char    *_executablePathUTF8String;  // full path to exe or shared library

   void    *_handle;                    // dlopen handle
   void    *_startAddress;              // load address range, if known
   void    *_endAddress;

   void    *_zipArchive;                // struct MulleZipArchive *, if zip backed
}


@property( copy) char   *pathUTF8String;
@property( copy) char   *executablePathUTF8String;


+ (instancetype) mainBundle;

//
// Returns a bundle backed by a zip archive appended to the main executable
// (payload after the last End-Of-Central-Directory record). Returns nil if
// there is no such archive. The archive is read (mmap'd) lazily.
//
+ (instancetype) embeddedBundle;

- (instancetype) initWithPathUTF8String:(char *) path;

//
// A bundle backed by a zip archive at the given path (mapped read-only).
// Only STORED (uncompressed) entries are served. Returns nil if the file
// does not exist or is not a usable zip.
//
- (instancetype) initWithZipPathUTF8String:(char *) path;


// factories (autoreleased), preferred over alloc/init/autorelease
+ (instancetype) mulleBundleWithPathUTF8String:(char *) path;
+ (instancetype) mulleBundleWithZipPathUTF8String:(char *) path;


//
// Find the bundle (loaded image) that contains the given address, e.g. a
// function or class pointer. Returns an autoreleased MulleBundle with its
// address range set, or nil if the address is not attributable.
// This does not use NSString/NSArray/NSDictionary.
//
+ (instancetype) bundleForAddress:(void *) address;


// loading of shared libraries
- (BOOL) isLoaded;
- (BOOL) loadBundle;
- (BOOL) unloadBundle;

- (void *) lookupSymbolUTF8String:(char *) name;


// resource location
//
// The returned char * is autoreleased, therefore valid until the current
// autorelease pool drains. Do not free it.
//
- (char *) resourcePathUTF8String;

- (char *) pathForResourceUTF8String:(char *) name
                              ofType:(char *) extension
                         inDirectory:(char *) subdirectory;


//
// Return the raw bytes of a resource, if the bundle can serve data directly
// (e.g. a zip/embedded bundle). Returns NULL and sets *length (if non-NULL)
// to 0 if not found or not supported. The returned pointer stays valid for
// the lifetime of the bundle (it points into the mapped archive) and must
// NOT be freed.
//
- (void *) dataForResourceUTF8String:(char *) name
                              ofType:(char *) extension
                         inDirectory:(char *) subdirectory
                              length:(size_t *) length;


// address containment (used to map a class back to its bundle)
- (BOOL) containsAddress:(void *) address;


//
// Platform defined methods. These are implemented in the respective
// platform categories (MulleBundle( Posix), MulleBundle( Linux), etc.).
// Declared optional so that the core can forward to them and platform
// categories can provide/override them.
//
@optional

// the OS specific executable path lookup
+ (char *) _mainExecutablePathUTF8String;

// the OS specific resource folder layout
- (char *) _resourcePathUTF8String;

// the OS specific executable determination for this bundle
- (char *) _executablePathUTF8String;

// the OS specific loader
- (BOOL) _loadBundle;
- (BOOL) _unloadBundle;
- (void *) _lookupSymbolUTF8String:(char *) name;

@end
