//
//  MulleZipArchive.c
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
#include "MulleZipArchive.h"

#include <stdlib.h>
#include <string.h>
#include <mulle-mmap/mulle-mmap.h>

#if defined( _WIN32)
# include <io.h>   // _get_osfhandle
#endif


#define ZIP_EOCD_SIGNATURE            0x06054b50u
#define ZIP_CENTRAL_SIGNATURE         0x02014b50u
#define ZIP_LOCAL_SIGNATURE           0x04034b50u

#define ZIP_EOCD_SIZE                 22
#define ZIP_CENTRAL_SIZE              46
#define ZIP_LOCAL_SIZE                30

#define ZIP_STORED                    0
#define ZIP_MAX_COMMENT               65535u


struct _MulleZipEntry
{
   char        *pathUTF8String;   // owned copy
   uint32_t    localHeaderOffset;
   uint32_t    compressedSize;
   uint32_t    uncompressedSize;
   uint16_t    compressionMethod;
};


struct MulleZipArchive
{
   void                    *bytes;      // mapped region (or caller owned)
   size_t                  length;
   size_t                  zipStart;    // offset of the archive within bytes
   int                     ownsMapping; // did we create the mapping (and unmap it)

   struct mulle_mmap       mmap;        // backing mapping, if ownsMapping

   struct _MulleZipEntry   *entries;
   size_t                  nEntries;
};


static uint16_t   read_u16( unsigned char *p)
{
   return( (uint16_t) p[ 0] | ((uint16_t) p[ 1] << 8));
}


static uint32_t   read_u32( unsigned char *p)
{
   return( (uint32_t) p[ 0] | ((uint32_t) p[ 1] << 8) |
           ((uint32_t) p[ 2] << 16) | ((uint32_t) p[ 3] << 24));
}


//
// Find the End Of Central Directory record by scanning backwards for the
// signature (the archive may have a trailing comment).
//
static unsigned char   *find_eocd( unsigned char *bytes, size_t length)
{
   size_t          i;
   size_t          min;
   unsigned char   *p;

   if( length < ZIP_EOCD_SIZE)
      return( NULL);

   min = length > (ZIP_EOCD_SIZE + ZIP_MAX_COMMENT)
            ? length - ZIP_MAX_COMMENT - ZIP_EOCD_SIZE
            : 0;

   i = length - ZIP_EOCD_SIZE;
   for(;;)
   {
      p = bytes + i;
      if( read_u32( p) == ZIP_EOCD_SIGNATURE)
      {
         // sanity: comment length must fit
         if( i + ZIP_EOCD_SIZE + read_u16( p + 20) <= length)
            return( p);
      }
      if( i == min)
         break;
      i--;
   }
   return( NULL);
}


static int   parse_central_directory( struct MulleZipArchive *archive)
{
   unsigned char           *eocd;
   unsigned char           *p;
   unsigned char           *end;
   unsigned char           *bytes;
   struct _MulleZipEntry   *entry;
   size_t                  nEntries;
   size_t                  cdOffset;
   size_t                  cdSize;
   size_t                  eocdOffset;
   size_t                  zipStart;
   size_t                  i;
   size_t                  nameLength;
   size_t                  extraLength;
   size_t                  commentLength;

   bytes = archive->bytes;

   eocd = find_eocd( bytes, archive->length);
   if( ! eocd)
      return( 0);

   nEntries = read_u16( eocd + 10);
   cdSize   = read_u32( eocd + 12);
   cdOffset = read_u32( eocd + 16);

   if( ! nEntries)
      return( 0);

   //
   // The central directory offset in the EOCD is relative to the start of
   // the zip archive. For an embedded archive (appended to an executable)
   // that start is not file offset 0. Recover it: the central directory
   // ends where the EOCD begins, so
   //    zipStart = eocdFileOffset - cdSize - cdOffset
   //
   eocdOffset = (size_t) (eocd - bytes);
   if( cdSize > eocdOffset || cdOffset > eocdOffset - cdSize)
      return( 0);
   zipStart = eocdOffset - cdSize - cdOffset;

   archive->zipStart = zipStart;

   if( cdOffset > archive->length || cdSize > archive->length - cdOffset)
      return( 0);

   archive->entries = calloc( nEntries, sizeof( struct _MulleZipEntry));
   if( ! archive->entries)
      return( 0);

   p   = bytes + zipStart + cdOffset;
   end = p + cdSize;

   for( i = 0; i < nEntries; i++)
   {
      if( p + ZIP_CENTRAL_SIZE > end)
         goto fail;
      if( read_u32( p) != ZIP_CENTRAL_SIGNATURE)
         goto fail;

      entry = &archive->entries[ i];

      entry->compressionMethod  = read_u16( p + 10);
      entry->compressedSize     = read_u32( p + 20);
      entry->uncompressedSize   = read_u32( p + 24);
      nameLength                = read_u16( p + 28);
      extraLength               = read_u16( p + 30);
      commentLength             = read_u16( p + 32);
      entry->localHeaderOffset  = read_u32( p + 42);

      if( p + ZIP_CENTRAL_SIZE + nameLength > end)
         goto fail;

      entry->pathUTF8String = malloc( nameLength + 1);
      if( ! entry->pathUTF8String)
         goto fail;
      memcpy( entry->pathUTF8String, p + ZIP_CENTRAL_SIZE, nameLength);
      entry->pathUTF8String[ nameLength] = 0;

      p += ZIP_CENTRAL_SIZE + nameLength + extraLength + commentLength;
   }

   archive->nEntries = nEntries;
   return( 1);

fail:
   for( i = 0; i < nEntries; i++)
      free( archive->entries[ i].pathUTF8String);
   free( archive->entries);
   archive->entries  = NULL;
   archive->nEntries = 0;
   return( 0);
}


//
// Takes ownership of an already established mapping (`mapping` != NULL and
// ownsMapping set) or of a caller owned byte range (`mapping` == NULL).
//
static struct MulleZipArchive   *zip_archive_open_mapped( void *bytes,
                                                         size_t length,
                                                         struct mulle_mmap *mapping)
{
   struct MulleZipArchive   *archive;

   archive = calloc( 1, sizeof( struct MulleZipArchive));
   if( ! archive)
      return( NULL);

   archive->bytes       = bytes;
   archive->length      = length;
   archive->ownsMapping = (mapping != NULL);
   if( mapping)
      archive->mmap = *mapping;

   if( ! parse_central_directory( archive))
   {
      if( archive->ownsMapping)
         _mulle_mmap_unmap( &archive->mmap);
      free( archive);
      return( NULL);
   }
   return( archive);
}


struct MulleZipArchive   *MulleZipArchiveOpenBytes( void *bytes, size_t length)
{
   if( ! bytes || ! length)
      return( NULL);

   return( zip_archive_open_mapped( bytes, length, NULL));
}


struct MulleZipArchive   *MulleZipArchiveOpenFile( char *path)
{
   struct mulle_mmap   mapping;
   struct MulleZipArchive   *archive;

   if( ! path)
      return( NULL);

   _mulle_mmap_init( &mapping, mulle_mmap_read);
   if( _mulle_mmap_map_file( &mapping, path))
      return( NULL);

   archive = zip_archive_open_mapped( _mulle_mmap_get_bytes( &mapping),
                                      _mulle_mmap_get_length( &mapping),
                                      &mapping);
   if( ! archive)
      return( NULL);
   return( archive);
}


//
// Map an already open file descriptor read-only. The mulle_mmap API keeps
// the handle external (is_handle_internal_ == 0), so the descriptor stays
// open with the caller.
//
// On Windows a CRT file descriptor must be translated into the underlying
// HANDLE; on POSIX it is the descriptor itself.
//
struct MulleZipArchive   *MulleZipArchiveOpenFileDescriptor( int fd)
{
   struct mulle_mmap        mapping;
   struct MulleZipArchive   *archive;
   mulle_mmap_file_t        handle;

   if( fd < 0)
      return( NULL);

#if defined( _WIN32)
   handle = (mulle_mmap_file_t) _get_osfhandle( fd);
   if( handle == MULLE_MMAP_INVALID_HANDLE)
      return( NULL);
#else
   handle = (mulle_mmap_file_t) fd;
#endif

   _mulle_mmap_init( &mapping, mulle_mmap_read);
   if( _mulle_mmap_map( &mapping, handle))
      return( NULL);

   archive = zip_archive_open_mapped( _mulle_mmap_get_bytes( &mapping),
                                      _mulle_mmap_get_length( &mapping),
                                      &mapping);
   if( ! archive)
      return( NULL);
   return( archive);
}


//
// An embedded archive is simply a zip appended to the file: the EOCD
// search still finds the trailing central directory. The leading bytes
// (the executable) are ignored, as there is no zip prefix logic.
//
struct MulleZipArchive   *MulleZipArchiveOpenEmbeddedInFile( char *path)
{
   return( MulleZipArchiveOpenFile( path));
}


void   MulleZipArchiveClose( struct MulleZipArchive *archive)
{
   size_t   i;

   if( ! archive)
      return;

   for( i = 0; i < archive->nEntries; i++)
      free( archive->entries[ i].pathUTF8String);
   free( archive->entries);

   if( archive->ownsMapping)
      _mulle_mmap_unmap( &archive->mmap);

   free( archive);
}


//
// For a STORED entry, the payload starts after the local file header,
// which repeats the name and extra field (their lengths may differ from
// the central directory copy, so re-read them from the local header).
//
void   *MulleZipArchiveDataForPath( struct MulleZipArchive *archive,
                                    char *path,
                                    size_t *length)
{
   struct _MulleZipEntry   *entry;
   unsigned char           *local;
   size_t                  i;
   size_t                  nameLength;
   size_t                  extraLength;
   size_t                  dataOffset;

   if( length)
      *length = 0;
   if( ! archive || ! path)
      return( NULL);

   entry = NULL;
   for( i = 0; i < archive->nEntries; i++)
   {
      if( ! strcmp( archive->entries[ i].pathUTF8String, path))
      {
         entry = &archive->entries[ i];
         break;
      }
   }

   if( ! entry)
      return( NULL);

   if( entry->compressionMethod != ZIP_STORED)
      return( NULL);

   if( entry->localHeaderOffset > archive->length ||
       entry->localHeaderOffset + ZIP_LOCAL_SIZE > archive->length)
      return( NULL);

   local = (unsigned char *) archive->bytes + archive->zipStart + entry->localHeaderOffset;
   if( read_u32( local) != ZIP_LOCAL_SIGNATURE)
      return( NULL);

   nameLength  = read_u16( local + 26);
   extraLength = read_u16( local + 28);

   dataOffset = archive->zipStart + entry->localHeaderOffset +
                ZIP_LOCAL_SIZE + nameLength + extraLength;
   if( dataOffset > archive->length ||
       entry->compressedSize > archive->length - dataOffset)
      return( NULL);

   if( length)
      *length = entry->compressedSize;

   return( (unsigned char *) archive->bytes + dataOffset);
}
