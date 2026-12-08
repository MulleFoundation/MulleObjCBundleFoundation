//
//  MulleBundle+Linux.m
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

#if defined( __linux__) || defined( __gnu_linux__)

#include <limits.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include <link.h>


struct _MulleBundleImageCollector
{
   struct _MulleBundleImage   *images;
   size_t                     count;
   size_t                     capacity;
   BOOL                       failed;
};


static int   collect_image( struct dl_phdr_info *info,
                            size_t size,
                            void *userinfo)
{
   struct _MulleBundleImageCollector   *collector;
   struct _MulleBundleImage            *image;
   uintptr_t                           section_end;
   uintptr_t                           start;
   uintptr_t                           end;
   unsigned int                        i;
   unsigned int                        n;

   collector = userinfo;
   if( collector->failed)
      return( 1);

   //
   // the main executable has an empty name here; use /proc/self/exe for it.
   // other images without an absolute path are injected, skip them.
   //
   if( info->dlpi_name && info->dlpi_name[ 0] && info->dlpi_name[ 0] != '/')
      return( 0);

   start = (uintptr_t) info->dlpi_addr;
   end   = start;

   n = info->dlpi_phnum;
   for( i = 0; i < n; i++)
   {
      section_end = start + info->dlpi_phdr[ i].p_vaddr + info->dlpi_phdr[ i].p_memsz;
      if( section_end > end)
         end = section_end;
   }

   if( collector->count + 1 >= collector->capacity)
   {
      size_t                     new_capacity;
      struct _MulleBundleImage   *new_images;

      new_capacity = collector->capacity ? collector->capacity * 2 : 16;
      new_images   = realloc( collector->images,
                              new_capacity * sizeof( struct _MulleBundleImage));
      if( ! new_images)
      {
         collector->failed = YES;
         return( 1);
      }
      collector->images   = new_images;
      collector->capacity = new_capacity;
   }

   image             = &collector->images[ collector->count];
   image->pathUTF8String = NULL;
   image->start      = (void *) start;
   image->end        = (void *) end;

   if( info->dlpi_name && info->dlpi_name[ 0])
      image->pathUTF8String = strdup( info->dlpi_name);
   else
   {
      char    buf[ PATH_MAX];
      ssize_t len;

      len = readlink( "/proc/self/exe", buf, sizeof( buf) - 1);
      if( len > 0)
      {
         buf[ len] = 0;
         image->pathUTF8String = strdup( buf);
      }
      else
         image->pathUTF8String = strdup( "");  // keep entry, unknown path
   }

   if( ! image->pathUTF8String)
   {
      collector->failed = YES;
      return( 1);
   }

   collector->count++;
   return( 0);
}


struct _MulleBundleImage   *MulleBundleCopyLoadedImageList( void)
{
   struct _MulleBundleImageCollector   collector;
   struct _MulleBundleImage            *images;

   memset( &collector, 0, sizeof( collector));

   dl_iterate_phdr( collect_image, &collector);

   if( collector.failed)
   {
      size_t   i;

      for( i = 0; i < collector.count; i++)
         free( collector.images[ i].pathUTF8String);
      free( collector.images);
      return( NULL);
   }

   images = realloc( collector.images,
                     (collector.count + 1) * sizeof( struct _MulleBundleImage));
   if( ! images)
   {
      size_t   i;

      for( i = 0; i < collector.count; i++)
         free( collector.images[ i].pathUTF8String);
      free( collector.images);
      return( NULL);
   }

   images[ collector.count].pathUTF8String = NULL;
   images[ collector.count].start          = NULL;
   images[ collector.count].end            = NULL;
   return( images);
}


@implementation MulleBundle( Linux)

//
// /proc/self/exe gives the absolute path of the running executable without
// needing NSProcessInfo.
//
+ (char *) _mainExecutablePathUTF8String
{
   char    buf[ PATH_MAX];
   ssize_t len;

   len = readlink( "/proc/self/exe", buf, sizeof( buf) - 1);
   if( len <= 0)
      return( NULL);
   buf[ len] = 0;
   return( MulleBundleOwnedStrdupUTF8String( buf));
}

@end

#endif
