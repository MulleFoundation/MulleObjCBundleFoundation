#import <MulleObjCBundleFoundation/MulleObjCBundleFoundation.h>
#import <MulleObjCBundleFoundation/MulleZipArchive.h>

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>


static int   check( char *label, int flag)
{
   mulle_printf( "%s: %s\n", label, flag ? "OK" : "FAIL");
   return( flag ? 0 : 1);
}


static void   put_u16( unsigned char *p, unsigned int v)
{
   p[ 0] = (unsigned char) (v & 0xFF);
   p[ 1] = (unsigned char) ((v >> 8) & 0xFF);
}


static void   put_u32( unsigned char *p, unsigned long v)
{
   p[ 0] = (unsigned char) (v & 0xFF);
   p[ 1] = (unsigned char) ((v >> 8) & 0xFF);
   p[ 2] = (unsigned char) ((v >> 16) & 0xFF);
   p[ 3] = (unsigned char) ((v >> 24) & 0xFF);
}


static size_t   build_stored_zip( unsigned char *buf, char *name, char *content)
{
   size_t        nameLen;
   size_t        dataLen;
   size_t        pos;
   unsigned long offset;
   unsigned char local[ 30];
   unsigned char central[ 46];
   unsigned char eocd[ 22];

   nameLen = strlen( name);
   dataLen = strlen( content);

   pos = 0;

   memset( local, 0, sizeof( local));
   put_u32( local, 0x04034b50);
   put_u16( local + 4, 20);
   put_u32( local + 18, (unsigned long) dataLen);
   put_u32( local + 22, (unsigned long) dataLen);
   put_u16( local + 26, (unsigned int) nameLen);
   memcpy( buf + pos, local, sizeof( local));  pos += sizeof( local);
   memcpy( buf + pos, name, nameLen);          pos += nameLen;
   memcpy( buf + pos, content, dataLen);       pos += dataLen;

   offset = pos;  // central directory begins here

   memset( central, 0, sizeof( central));
   put_u32( central, 0x02014b50);
   put_u16( central + 4, 20);
   put_u16( central + 6, 20);
   put_u32( central + 20, (unsigned long) dataLen);
   put_u32( central + 24, (unsigned long) dataLen);
   put_u16( central + 28, (unsigned int) nameLen);
   memcpy( buf + pos, central, sizeof( central)); pos += sizeof( central);
   memcpy( buf + pos, name, nameLen);             pos += nameLen;

   memset( eocd, 0, sizeof( eocd));
   put_u32( eocd, 0x06054b50);
   put_u16( eocd + 8, 1);
   put_u16( eocd + 10, 1);
   put_u32( eocd + 12, (unsigned long) (sizeof( central) + nameLen));
   put_u32( eocd + 16, offset);
   memcpy( buf + pos, eocd, sizeof( eocd)); pos += sizeof( eocd);

   return( pos);
}


//
// Copy the running executable, append a stored zip with "levels/one.txt",
// then open it as an embedded archive and read the entry back.
//
int   main( int argc, char *argv[])
{
   struct MulleZipArchive   *archive;
   unsigned char            zip[ 1024];
   unsigned char            copybuf[ 65536];
   FILE                     *in;
   FILE                     *out;
   size_t                   zipLen;
   size_t                   n;
   void                     *data;
   size_t                   len;
   int                      errors;
   char                     *exe;

   errors = 0;

   zipLen = build_stored_zip( zip, "levels/one.txt", "LEVEL");

   exe = "/proc/self/exe";
   in  = fopen( exe, "rb");
   out = fopen( "/tmp/mulle_embedded_payload.bin", "wb");
   if( ! in || ! out)
   {
      mulle_printf( "could not prepare payload\n");
      return( 1);
   }

   while( (n = fread( copybuf, 1, sizeof( copybuf), in)) > 0)
      fwrite( copybuf, 1, n, out);
   fwrite( zip, 1, zipLen, out);
   fclose( in);
   fclose( out);

   archive = MulleZipArchiveOpenEmbeddedInFile( "/tmp/mulle_embedded_payload.bin");
   errors += check( "open embedded archive", archive != NULL);

   if( archive)
   {
      data = MulleZipArchiveDataForPath( archive, "levels/one.txt", &len);
      errors += check( "embedded entry found", data != NULL && len == 5);
      if( data)
         errors += check( "embedded content", memcmp( data, "LEVEL", 5) == 0);

      data = MulleZipArchiveDataForPath( archive, "nope", &len);
      errors += check( "embedded missing", data == NULL && len == 0);

      MulleZipArchiveClose( archive);
   }

   unlink( "/tmp/mulle_embedded_payload.bin");
   return( errors ? 1 : 0);
}
