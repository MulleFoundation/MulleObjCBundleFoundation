//
//  MulleZipArchive.h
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
#ifndef mulle_zip_archive_h__
#define mulle_zip_archive_h__

#include <stddef.h>
#include <stdint.h>

#include "include.h"

// MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL expands to MULLE_C_GLOBAL, which this
// plain C header can not get through the ObjC include chain.
#include <mulle-c11/mulle-c11-feature.h>


//
// A minimal, dependency free zip reader. Only STORED (uncompressed) entries
// can be served. The archive is either mmap'd from a file or from a region
// discovered at the end of the main executable (see the "embedded" variants).
//
struct MulleZipArchive;


// open from an already-mapped/caller-owned memory range (not freed on close)
MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL
struct MulleZipArchive    *MulleZipArchiveOpenBytes( void *bytes, size_t length);
// open by mapping the file at `path` read-only
MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL
struct MulleZipArchive    *MulleZipArchiveOpenFile( char *path);
// open by mapping an already open file descriptor (descriptor stays open)
MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL
struct MulleZipArchive    *MulleZipArchiveOpenFileDescriptor( int fd);
MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL
void   MulleZipArchiveClose( struct MulleZipArchive *archive);


//
// Returns a pointer to the (STORED) contents of the entry named `path`, or
// NULL if not found / not stored. *length (if non-NULL) receives the size.
// The pointer stays valid as long as the archive is open.
//
MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL
void   *MulleZipArchiveDataForPath( struct MulleZipArchive *archive,
                                    char *path,
                                    size_t *length);


//
// Locate a zip archive appended to the given file (e.g. the running
// executable) and map it. Returns NULL if no valid archive is found.
//
MULLE_OBJC_BUNDLE_FOUNDATION_GLOBAL
struct MulleZipArchive    *MulleZipArchiveOpenEmbeddedInFile( char *path);

#endif
