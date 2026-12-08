//
//  MulleBundle+Posix.m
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
#define _GNU_SOURCE

#import "MulleBundle-Private.h"

#include <dlfcn.h>
#include <errno.h>
#include <sys/stat.h>
#include <unistd.h>


BOOL   MulleBundleIsDirectory( char *path)
{
   struct stat   info;

   if( ! path || ! *path)
      return( NO);
   if( stat( path, &info))
      return( NO);
   return( S_ISDIR( info.st_mode));
}


BOOL   MulleBundleIsReadableFile( char *path)
{
   return( path && *path && access( path, R_OK) == 0);
}


@implementation MulleBundle( Posix)

//
// POSIX layout: <root>/bin/<exe> and resources under <root>/share/<name>.
//
- (char *) _resourcePathUTF8String
{
   char   *exe;
   char   *name;
   char   *base;
   char   *share;

   exe = [self executablePathUTF8String];
   if( ! exe)
      return( [self pathUTF8String]);

   name = MulleBundlePathLastComponentUTF8String( exe);
   name = MulleBundlePathDeleteExtensionUTF8String( name);

   // strip a "lib" prefix for libfoo.so style names
   if( name && name[ 0] == 'l' && name[ 1] == 'i' && name[ 2] == 'b')
      name = MulleBundleStrdupUTF8String( name + 3);

   base  = MulleBundlePathDeleteLastComponentUTF8String( exe);  // remove a.out
   base  = MulleBundlePathDeleteLastComponentUTF8String( base); // remove bin
   share = MulleBundlePathJoinUTF8String( base, "share");
   return( MulleBundlePathJoinUTF8String( share, name));
}


//
// If the bundle path is a file, it is the executable. Otherwise there is no
// executable (e.g. a plain directory).
//
- (char *) _executablePathUTF8String
{
   if( ! _pathUTF8String)
      return( NULL);

   if( MulleBundleIsDirectory( _pathUTF8String))
      return( NULL);

   if( MulleBundleIsReadableFile( _pathUTF8String))
      return( _pathUTF8String);

   return( NULL);
}


//
// dlopen / dlclose / dlsym. Works on all POSIX platforms that have libdl
// (Linux, BSD, Darwin). Darwin may override for Mach-O specifics.
//
- (BOOL) _loadBundle
{
   char   *c_path;

   c_path = [self executablePathUTF8String];
   if( ! c_path || ! MulleBundleIsReadableFile( c_path))
   {
      errno = EINVAL;
      return( NO);
   }

   _handle = dlopen( c_path, RTLD_LAZY);
   return( _handle != NULL);
}


- (BOOL) _unloadBundle
{
   if( ! _handle)
      return( NO);

   dlclose( _handle);
   _handle = NULL;
   return( YES);
}


- (void *) _lookupSymbolUTF8String:(char *) name
{
   if( ! name || ! _handle)
      return( NULL);
   return( dlsym( _handle, name));
}

@end
