//
//  MulleBundle+Darwin.m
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
#define _DARWIN_C_SOURCE

#import "MulleBundle-Private.h"

#if defined( __APPLE__)

#include <limits.h>
#include <stdlib.h>
#include <string.h>
#include <mach-o/dyld.h>
#include <mach-o/loader.h>


static void   image_range( struct _MulleBundleImage *image, void *header)
{
   struct load_command        *cmd;
   struct segment_command     *segment;
   struct segment_command_64  *segment64;
   uintptr_t                  section_end;
   uintptr_t                  end;
   uintptr_t                  start;
   int                        ncmd;

   start = (uintptr_t) header;
   end   = start;

   if( ((struct mach_header *) header)->magic == MH_MAGIC_64)
   {
      ncmd = ((struct mach_header_64 *) header)->ncmds;
      cmd  = (struct load_command *) &((uint8_t *) header)[ sizeof( struct mach_header_64)];
   }
   else
   {
      ncmd = ((struct mach_header *) header)->ncmds;
      cmd  = (struct load_command *) &((uint8_t *) header)[ sizeof( struct mach_header)];
   }

   while( --ncmd >= 0)
   {
      switch( cmd->cmd)
      {
      default :
         break;

      case LC_SEGMENT_64 :
         segment64   = (struct segment_command_64 *) cmd;
         section_end = (uintptr_t) (segment64->vmaddr + segment64->vmsize);
         if( section_end > end)
            end = section_end;
         break;

      case LC_SEGMENT :
         segment     = (struct segment_command *) cmd;
         section_end = (uintptr_t) (segment->vmaddr + segment->vmsize);
         if( section_end > end)
            end = section_end;
         break;
      }

      cmd = (struct load_command *) &((uint8_t *) cmd)[ cmd->cmdsize];
   }

   image->start = (void *) start;
   image->end   = (void *) end;
}


struct _MulleBundleImage   *MulleBundleCopyLoadedImageList( void)
{
   struct _MulleBundleImage   *images;
   char                       *s;
   uint32_t                   i;
   uint32_t                   j;
   uint32_t                   n;

   n      = _dyld_image_count();
   images = calloc( n + 1, sizeof( struct _MulleBundleImage));
   if( ! images)
      return( NULL);

   j = 0;
   for( i = 0; i < n; i++)
   {
      s = (char *) _dyld_get_image_name( i);
      if( ! s || ! s[ 0] || s[ 0] != '/')
         continue;

      images[ j].pathUTF8String = strdup( s);
      image_range( &images[ j], _dyld_get_image_header( i));

      if( ! images[ j].pathUTF8String)
      {
         MulleBundleFreeLoadedImageList( images);
         return( NULL);
      }
      j++;
   }

   images[ j].pathUTF8String = NULL;
   return( images);
}


@implementation MulleBundle( Darwin)

+ (char *) _mainExecutablePathUTF8String
{
   char       buf[ PATH_MAX];
   uint32_t   size;
   char       *tmp;

   size = sizeof( buf);
   if( ! _NSGetExecutablePath( buf, &size))
      return( MulleBundleOwnedStrdupUTF8String( buf));

   // buffer too small, size now holds the required size
   tmp = malloc( size);
   if( ! tmp)
      return( NULL);

   if( _NSGetExecutablePath( tmp, &size))
   {
      free( tmp);
      return( NULL);
   }

   {
      char   *result;

      result = MulleBundleOwnedStrdupUTF8String( tmp);
      free( tmp);
      return( result);
   }
}

@end

#endif
