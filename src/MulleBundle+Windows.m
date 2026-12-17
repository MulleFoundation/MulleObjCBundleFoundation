//
//  MulleBundle+Windows.m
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

#if defined( _WIN32)

#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include <windows.h>
#include <psapi.h>


//
// GetModuleFileNameW returns UTF-16. MulleBundle stores UTF-8 (malloc'd)
// C strings, so convert here instead of going through NSString. That keeps
// this file usable during startup, before the ObjC string machinery is up.
//
static char   *utf8_string_from_wide( wchar_t *s, DWORD len)
{
   int    utf8_len;
   char   *result;

   utf8_len = WideCharToMultiByte( CP_UTF8, 0, s, (int) len,
                                   NULL, 0, NULL, NULL);
   if( utf8_len <= 0)
      return( NULL);

   result = malloc( (size_t) utf8_len + 1);
   if( ! result)
      return( NULL);

   utf8_len = WideCharToMultiByte( CP_UTF8, 0, s, (int) len,
                                   result, utf8_len, NULL, NULL);
   if( utf8_len <= 0)
   {
      free( result);
      return( NULL);
   }

   result[ utf8_len] = 0;

   //
   // MulleBundle's path helpers (join, delete last component, last
   // component) only know '/'. Keep the paths it stores in that form, the
   // Win32 file APIs accept forward slashes as well.
   //
   {
      int   i;

      for( i = 0; i < utf8_len; i++)
         if( result[ i] == '\\')
            result[ i] = '/';
   }

   return( result);
}


static void   free_images( struct _MulleBundleImage *images, size_t count)
{
   size_t   i;

   for( i = 0; i < count; i++)
      free( images[ i].pathUTF8String);
   free( images);
}


//
// EnumProcessModules only reports how much space it wanted, it does not
// truncate gracefully, so grow the buffer until the reported size fits.
// Everything EnumProcessModules and GetModuleInformation need lives in
// kernel32 (PSAPI_VERSION 2), so no extra library is required.
//
struct _MulleBundleImage   *MulleBundleCopyLoadedImageList( void)
{
   HMODULE                     *modules;
   struct _MulleBundleImage    *images;
   MODULEINFO                  info;
   DWORD                       needed;
   DWORD                       capacity;
   DWORD                       count;
   DWORD                       i;
   size_t                      j;

   capacity = 0;
   modules  = NULL;
   needed   = 0;

   for(;;)
   {
      DWORD       new_capacity;
      HMODULE     *new_modules;

      new_capacity = capacity ? capacity * 2 : 256;

      new_modules = realloc( modules, new_capacity * sizeof( HMODULE));
      if( ! new_modules)
      {
         free( modules);
         return( NULL);
      }

      modules  = new_modules;
      capacity = new_capacity;

      if( ! EnumProcessModules( GetCurrentProcess(), modules,
                                capacity * sizeof( HMODULE), &needed))
      {
         free( modules);
         return( NULL);
      }

      //
      // If the buffer was too small EnumProcessModules filled it with the
      // modules that fit and needed now holds the space the whole list
      // requires. Retry with a buffer that is large enough.
      //
      if( needed <= capacity * sizeof( HMODULE))
         break;
   }

   count  = needed / sizeof( HMODULE);
   images = calloc( count + 1, sizeof( struct _MulleBundleImage));
   if( ! images)
   {
      free( modules);
      return( NULL);
   }

   j = 0;
   for( i = 0; i < count; i++)
   {
      wchar_t   path[ MAX_PATH];
      DWORD     len;

      if( ! GetModuleInformation( GetCurrentProcess(), modules[ i],
                                  &info, sizeof( info)))
         continue;

      len = GetModuleFileNameW( modules[ i], path,
                                sizeof( path) / sizeof( path[ 0]));
      if( ! len || len >= sizeof( path) / sizeof( path[ 0]))
         continue;

      images[ j].pathUTF8String = utf8_string_from_wide( path, len);
      if( ! images[ j].pathUTF8String)
      {
         free_images( images, j);
         free( modules);
         return( NULL);
      }

      images[ j].start = info.lpBaseOfDll;
      images[ j].end   = (void *) ((uintptr_t) info.lpBaseOfDll + info.SizeOfImage);
      j++;
   }

   free( modules);

   //
   // calloc zeroed the terminating entry (pathUTF8String == NULL), which
   // is what MulleBundleFreeLoadedImageList expects.
   //
   return( images);
}


@implementation MulleBundle( Windows)

//
// Windows counterpart of /proc/self/exe and _NSGetExecutablePath. The
// generic MulleBundle code returns nil from mainBundle/embeddedBundle when
// the platform does not provide this, so it is not optional.
//
+ (char *) _mainExecutablePathUTF8String
{
   wchar_t   path[ MAX_PATH];
   DWORD     len;

   len = GetModuleFileNameW( NULL, path, sizeof( path) / sizeof( path[ 0]));
   if( ! len || len >= sizeof( path) / sizeof( path[ 0]))
      return( NULL);

   return( utf8_string_from_wide( path, len));
}

@end

#endif
