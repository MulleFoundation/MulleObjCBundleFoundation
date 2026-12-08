#import <MulleObjCBundleFoundation/MulleObjCBundleFoundation.h>
#import <MulleObjCBundleFoundation/MulleZipArchive.h>

#include <fcntl.h>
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


//
// Write a minimal STORED zip with one file `name` containing `content`.
//
static int   write_stored_zip( char *path, char *name, char *content)
{
   FILE          *fp;
   size_t        nameLen;
   size_t        dataLen;
   unsigned char local[ 30];
   unsigned char central[ 46];
   unsigned char eocd[ 22];
   unsigned long offset;

   nameLen = strlen( name);
   dataLen = strlen( content);

   fp = fopen( path, "wb");
   if( ! fp)
      return( 0);

   // local file header
   memset( local, 0, sizeof( local));
   put_u32( local, 0x04034b50);
   put_u16( local + 4, 20);        // version needed
   put_u16( local + 8, 0);         // method: stored
   put_u32( local + 14, 0);        // crc (unchecked by reader)
   put_u32( local + 18, (unsigned long) dataLen);  // compressed size
   put_u32( local + 22, (unsigned long) dataLen);  // uncompressed size
   put_u16( local + 26, (unsigned int) nameLen);
   put_u16( local + 28, 0);

   fwrite( local, 1, sizeof( local), fp);
   fwrite( name, 1, nameLen, fp);
   fwrite( content, 1, dataLen, fp);

   offset = 30 + nameLen + dataLen;  // start of central directory

   // central directory header
   memset( central, 0, sizeof( central));
   put_u32( central, 0x02014b50);
   put_u16( central + 4, 20);      // version made by
   put_u16( central + 6, 20);      // version needed
   put_u16( central + 10, 0);      // method
   put_u32( central + 16, (unsigned long) dataLen);  // crc
   put_u32( central + 20, (unsigned long) dataLen);  // compressed
   put_u32( central + 24, (unsigned long) dataLen);  // uncompressed
   put_u16( central + 28, (unsigned int) nameLen);
   put_u16( central + 30, 0);
   put_u16( central + 32, 0);
   put_u32( central + 42, 0);      // local header offset

   fwrite( central, 1, sizeof( central), fp);
   fwrite( name, 1, nameLen, fp);

   // end of central directory
   memset( eocd, 0, sizeof( eocd));
   put_u32( eocd, 0x06054b50);
   put_u16( eocd + 8, 1);          // entries on disk
   put_u16( eocd + 10, 1);         // total entries
   put_u32( eocd + 12, (unsigned long) (sizeof( central) + nameLen));
   put_u32( eocd + 16, offset);
   put_u16( eocd + 20, 0);

   fwrite( eocd, 1, sizeof( eocd), fp);
   fclose( fp);
   return( 1);
}


int   main( int argc, char *argv[])
{
   MulleBundle   *bundle;
   char          *data;
   size_t        len;
   int           errors;
   char          path[ 64] = "/tmp/mullezipXXXXXX";
   int           fd;

   errors = 0;

   fd = mkstemp( path);
   if( fd < 0)
   {
      mulle_printf( "mkstemp failed\n");
      return( 1);
   }
   close( fd);

   if( ! write_stored_zip( path, "sprites/hero.txt", "HERO"))
   {
      mulle_printf( "could not write zip\n");
      return( 1);
   }

   bundle = [[[MulleBundle alloc] initWithZipPathUTF8String:path] autorelease];
   errors += check( "open zip bundle", bundle != nil);

   if( bundle)
   {
      data = [bundle dataForResourceUTF8String:"hero"
                                         ofType:"txt"
                                    inDirectory:"sprites"
                                         length:&len];
      errors += check( "found hero.txt", data != NULL && len == 4);
      if( data)
         errors += check( "content matches", memcmp( data, "HERO", 4) == 0);

      data = [bundle dataForResourceUTF8String:"missing"
                                         ofType:"txt"
                                    inDirectory:"sprites"
                                         length:&len];
      errors += check( "missing is NULL", data == NULL && len == 0);
   }

   //
   // Third scenario: open the archive via a file descriptor.
   //
   {
      struct MulleZipArchive   *archive;
      void                     *bytes;
      size_t                   len2;
      int                      zfd;

      zfd     = open( path, O_RDONLY);
      archive = MulleZipArchiveOpenFileDescriptor( zfd);
      close( zfd);
      errors += check( "open zip by fd", archive != NULL);
      if( archive)
      {
         bytes = MulleZipArchiveDataForPath( archive, "sprites/hero.txt", &len2);
         errors += check( "fd entry found", bytes != NULL && len2 == 4);
         MulleZipArchiveClose( archive);
      }
   }

   unlink( path);

   //
   // Negative cases: garbage bytes are not a zip, truncated EOCD is not a zip.
   //
   {
      struct MulleZipArchive   *archive;
      char                     garbage[ 128];

      memset( garbage, 0xAB, sizeof( garbage));
      archive = MulleZipArchiveOpenBytes( garbage, sizeof( garbage));
      errors += check( "garbage is not zip", archive == NULL);

      archive = MulleZipArchiveOpenBytes( NULL, 0);
      errors += check( "null bytes not zip", archive == NULL);

      // a valid zip missing its tail (truncated) must fail to open
      archive = MulleZipArchiveOpenBytes( garbage, 10);
      errors += check( "truncated not zip", archive == NULL);
   }

   //
   // Second case: a real zip produced by the Info-ZIP `zip` tool (if
   // available). Confirms compatibility with standard tooling, not just our
   // handcrafted layout.
   //
   if( system( "command -v zip >/dev/null 2>&1") == 0)
   {
      if( system( "rm -rf /tmp/mz && mkdir -p /tmp/mz/data "
                  "&& echo REALCONTENT > /tmp/mz/data/real.txt "
                  "&& cd /tmp/mz && zip -0 -q real.zip data/real.txt") == 0)
      {
         bundle = [[[MulleBundle alloc] initWithZipPathUTF8String:"/tmp/mz/real.zip"] autorelease];
         errors += check( "open real zip", bundle != nil);
         if( bundle)
         {
            data = [bundle dataForResourceUTF8String:"real"
                                               ofType:"txt"
                                          inDirectory:"data"
                                               length:&len];
            errors += check( "real zip entry found", data != NULL && len == 12);
            if( data)
               errors += check( "real zip content", memcmp( data, "REALCONTENT\n", 12) == 0);
         }
         system( "rm -rf /tmp/mz");
      }
   }

   return( errors ? 1 : 0);
}
