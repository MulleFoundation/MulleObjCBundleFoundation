//
//  MulleBundle.m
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
#import "MulleBundle-Private.h"
#import "MulleZipArchive.h"


char   *MulleBundlePathJoinUTF8String( char *a, char *b)
{
   size_t   alen;
   size_t   blen;
   BOOL     need_slash;
   char     *buf;

   if( ! a)
      return( NULL);

   alen       = strlen( a);
   blen       = b ? strlen( b) : 0;
   need_slash = alen && a[ alen - 1] != '/';

   if( ! blen)
      return( MulleBundleStrdupUTF8String( a));

   buf = MulleObjCCallocAutoreleased( alen + (need_slash ? 1 : 0) + blen + 1,
                                      sizeof( char));
   memcpy( buf, a, alen);
   if( need_slash)
      buf[ alen++] = '/';
   memcpy( buf + alen, b, blen + 1);
   return( buf);
}


char   *MulleBundlePathAppendExtensionUTF8String( char *name, char *extension)
{
   size_t   nlen;
   size_t   elen;
   char     *buf;

   if( ! name)
      return( NULL);
   if( ! extension || ! *extension)
      return( MulleBundleStrdupUTF8String( name));

   nlen = strlen( name);
   elen = strlen( extension);

   buf = MulleObjCCallocAutoreleased( nlen + 1 + elen + 1, sizeof( char));
   memcpy( buf, name, nlen);
   buf[ nlen] = '.';
   memcpy( buf + nlen + 1, extension, elen + 1);
   return( buf);
}


char   *MulleBundlePathDeleteLastComponentUTF8String( char *path)
{
   char   *slash;
   size_t len;
   char   *buf;

   if( ! path)
      return( NULL);

   len = strlen( path);
   // ignore trailing slashes
   while( len > 1 && path[ len - 1] == '/')
      len--;

   slash = NULL;
   while( len)
   {
      if( path[ len - 1] == '/')
      {
         slash = &path[ len - 1];
         break;
      }
      len--;
   }

   if( ! slash)
      return( MulleBundleStrdupUTF8String( "."));

   // root
   if( slash == path)
      len = 1;
   else
      len = (size_t) (slash - path);

   buf = MulleObjCCallocAutoreleased( len + 1, sizeof( char));
   memcpy( buf, path, len);
   buf[ len] = 0;
   return( buf);
}


char   *MulleBundlePathDeleteExtensionUTF8String( char *path)
{
   char   *slash;
   char   *dot;
   size_t len;
   char   *buf;

   if( ! path)
      return( NULL);

   slash = strrchr( path, '/');
   dot   = strrchr( slash ? slash + 1 : path, '.');
   if( ! dot)
      return( MulleBundleStrdupUTF8String( path));

   len = (size_t) (dot - path);
   buf = MulleObjCCallocAutoreleased( len + 1, sizeof( char));
   memcpy( buf, path, len);
   buf[ len] = 0;
   return( buf);
}


char   *MulleBundlePathLastComponentUTF8String( char *path)
{
   char   *slash;

   if( ! path)
      return( NULL);

   slash = strrchr( path, '/');
   return( MulleBundleStrdupUTF8String( slash ? slash + 1 : path));
}


void   MulleBundleFreeLoadedImageList( struct _MulleBundleImage *images)
{
   struct _MulleBundleImage   *p;

   if( ! images)
      return;

   for( p = images; p->pathUTF8String; p++)
      free( p->pathUTF8String);
   free( images);
}


@implementation MulleBundle

- (void) _setStartAddress:(void *) start
                     end:(void *) end
{
   _startAddress = start;
   _endAddress   = end;
}


//
// Enumerate the loaded images and return a new bundle for the one whose
// address range contains the given address.
//
+ (instancetype) bundleForAddress:(void *) address
{
   struct _MulleBundleImage   *images;
   struct _MulleBundleImage   *p;
   MulleBundle                *bundle;
   char                       *path;

   if( ! address)
      return( nil);

   images = MulleBundleCopyLoadedImageList();
   if( ! images)
      return( nil);

   bundle = nil;
   for( p = images; p->pathUTF8String; p++)
   {
      if( (uintptr_t) p->start <= (uintptr_t) address &&
          (uintptr_t) address < (uintptr_t) p->end)
      {
         path   = MulleBundleStrdupUTF8String( p->pathUTF8String);
         bundle = [[[self alloc] initWithPathUTF8String:path] autorelease];
         [bundle _setStartAddress:p->start
                              end:p->end];
         break;
      }
   }

   MulleBundleFreeLoadedImageList( images);
   return( bundle);
}


- (instancetype) initWithPathUTF8String:(char *) path
{
   if( ! path || ! *path)
   {
      [self release];
      return( nil);
   }

   self = [self init];
   if( ! self)
      return( nil);

   [self setPathUTF8String:path];
   return( self);
}


- (instancetype) initWithZipPathUTF8String:(char *) path
{
   struct MulleZipArchive   *archive;

   if( ! path || ! *path)
   {
      [self release];
      return( nil);
   }

   archive = MulleZipArchiveOpenFile( path);
   if( ! archive)
   {
      [self release];
      return( nil);
   }

   self = [self init];
   if( ! self)
   {
      MulleZipArchiveClose( archive);
      return( nil);
   }

   [self setPathUTF8String:path];
   _zipArchive = archive;
   return( self);
}


+ (instancetype) mulleBundleWithPathUTF8String:(char *) path
{
   return( [[[self alloc] initWithPathUTF8String:path] autorelease]);
}


+ (instancetype) mulleBundleWithZipPathUTF8String:(char *) path
{
   return( [[[self alloc] initWithZipPathUTF8String:path] autorelease]);
}


+ (instancetype) embeddedBundle
{
   struct MulleZipArchive   *archive;
   MulleBundle              *bundle;
   char                     *exe;

   if( ![self respondsToSelector:@selector( _mainExecutablePathUTF8String)])
      return( nil);

   exe = [self _mainExecutablePathUTF8String];
   if( ! exe)
      return( nil);

   archive = MulleZipArchiveOpenEmbeddedInFile( exe);
   if( ! archive)
   {
      free( exe);
      return( nil);
   }

   bundle = [[[self alloc] init] autorelease];
   [bundle setPathUTF8String:exe];
   [bundle setExecutablePathUTF8String:exe];
   bundle->_zipArchive = archive;
   free( exe);

   return( bundle);
}


- (void) dealloc
{
   [self unloadBundle];

   if( _zipArchive)
      MulleZipArchiveClose( _zipArchive);

   [self setPathUTF8String:NULL];
   [self setExecutablePathUTF8String:NULL];

   [super dealloc];
}


- (char *) pathUTF8String
{
   return( _pathUTF8String);
}


- (void) setPathUTF8String:(char *) s
{
   char   *copy;

   copy = MulleBundleOwnedStrdupUTF8String( s);
   if( _pathUTF8String)
      free( _pathUTF8String);
   _pathUTF8String = copy;
}


//
// For an "already loaded" bundle (a file), the executable is the path
// itself. Otherwise ask the platform category.
//
- (char *) executablePathUTF8String
{
   char   *exe;

   if( _executablePathUTF8String)
      return( _executablePathUTF8String);

   if( _pathUTF8String && ! MulleBundleIsDirectory( _pathUTF8String))
   {
      [self setExecutablePathUTF8String:_pathUTF8String];
      return( _executablePathUTF8String);
   }

   // let the platform category figure it out (may return NULL)
   if( [self respondsToSelector:@selector( _executablePathUTF8String)])
   {
      exe = [self _executablePathUTF8String];
      if( exe)
         [self setExecutablePathUTF8String:exe];
   }

   return( _executablePathUTF8String);
}


- (void) setExecutablePathUTF8String:(char *) s
{
   char   *copy;

   copy = MulleBundleOwnedStrdupUTF8String( s);
   if( _executablePathUTF8String)
      free( _executablePathUTF8String);
   _executablePathUTF8String = copy;
}


- (BOOL) isLoaded
{
   return( _handle != NULL);
}


+ (instancetype) mainBundle
{
   char         *exe;
   char         *root;
   MulleBundle  *bundle;

   if( ![self respondsToSelector:@selector( _mainExecutablePathUTF8String)])
      return( nil);

   exe = [self _mainExecutablePathUTF8String];
   if( ! exe)
      return( nil);

   root   = MulleBundlePathDeleteLastComponentUTF8String( exe);
   bundle = [[[self alloc] initWithPathUTF8String:root] autorelease];

   [bundle setExecutablePathUTF8String:exe];
   free( exe);

   return( bundle);
}


- (char *) resourcePathUTF8String
{
   if( [self respondsToSelector:@selector( _resourcePathUTF8String)])
      return( [self _resourcePathUTF8String]);
   return( _pathUTF8String);
}


- (char *) pathForResourceUTF8String:(char *) name
                              ofType:(char *) extension
                         inDirectory:(char *) subdirectory
{
   char   *root;
   char   *dir;
   char   *filename;
   char   *path;

   if( ! name)
      return( NULL);

   root = [self resourcePathUTF8String];
   if( ! root)
      return( NULL);

   dir = subdirectory ? MulleBundlePathJoinUTF8String( root, subdirectory) : root;

   filename = MulleBundlePathAppendExtensionUTF8String( name, extension);
   path     = MulleBundlePathJoinUTF8String( dir, filename);

   if( MulleBundleIsReadableFile( path))
      return( path);

   return( NULL);
}


- (void *) dataForResourceUTF8String:(char *) name
                              ofType:(char *) extension
                         inDirectory:(char *) subdirectory
                              length:(size_t *) length
{
   char                        *filename;
   char                        *zipPath;
   struct MulleZipArchive      *archive;
   size_t                      len;
   void                        *data;

   if( length)
      *length = 0;
   if( ! name || ! _zipArchive)
      return( NULL);

   archive = _zipArchive;

   filename = MulleBundlePathAppendExtensionUTF8String( name, extension);
   zipPath  = subdirectory ? MulleBundlePathJoinUTF8String( subdirectory, filename)
                           : filename;

   // zip entries do not have a leading slash; strip it if present
   while( zipPath && zipPath[ 0] == '/')
      zipPath++;

   data = MulleZipArchiveDataForPath( archive, zipPath, &len);
   if( data && length)
      *length = len;

   return( data);
}


- (BOOL) containsAddress:(void *) address
{
   return( (uintptr_t) _startAddress <= (uintptr_t) address &&
           (uintptr_t) address < (uintptr_t) _endAddress);
}


- (BOOL) loadBundle
{
   if( _handle)
      return( YES);
   if( [self respondsToSelector:@selector( _loadBundle)])
      return( [self _loadBundle]);
   return( NO);
}


- (BOOL) unloadBundle
{
   if( ! _handle)
      return( NO);
   if( [self respondsToSelector:@selector( _unloadBundle)])
      return( [self _unloadBundle]);
   return( NO);
}


- (void *) lookupSymbolUTF8String:(char *) name
{
   if( ! name || ! _handle)
      return( NULL);
   if( [self respondsToSelector:@selector( _lookupSymbolUTF8String:)])
      return( [self _lookupSymbolUTF8String:name]);
   return( NULL);
}

@end
