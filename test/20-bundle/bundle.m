#import <MulleObjCBundleFoundation/MulleObjCBundleFoundation.h>

#include <string.h>
#include <stdio.h>


static int   check( char *label, BOOL flag)
{
   mulle_printf( "%s: %s\n", label, flag ? "OK" : "FAIL");
   return( flag ? 0 : 1);
}


//
// MulleBundle stores paths with '/' separators on all platforms, but an
// absolute Windows path still starts with a drive letter.
//
static BOOL   is_absolute_path( char *path)
{
   if( ! path)
      return( NO);

#if defined( _WIN32)
   if( (path[ 0] >= 'A' && path[ 0] <= 'Z') ||
       (path[ 0] >= 'a' && path[ 0] <= 'z'))
      return( path[ 1] == ':' && (path[ 2] == '/' || path[ 2] == '\\'));
   return( NO);
#else
   return( path[ 0] == '/');
#endif
}


int   main( int argc, char *argv[])
{
   MulleBundle   *bundle;
   char          *path;
   char          *resource;
   void          *sym;
   int           errors;

   errors = 0;

   bundle = [MulleBundle mainBundle];
   errors += check( "mainBundle", bundle != nil);

   path = [bundle pathUTF8String];
   errors += check( "mainBundle path is absolute", is_absolute_path( path));

   path = [bundle executablePathUTF8String];
   errors += check( "executablePath exists", path != NULL);

   resource = [bundle resourcePathUTF8String];
   errors += check( "resourcePath exists", resource != NULL);

   //
   // point a bundle at libc and load it, then look up a known symbol
   //
#if defined( __linux__) || defined( __APPLE__)
   {
      MulleBundle   *libc;

      libc = [[[MulleBundle alloc] initWithPathUTF8String:"/lib/x86_64-linux-gnu/libc.so.6"] autorelease];
      if( libc)
      {
         errors += check( "libc bundle created", NO == [libc isLoaded]);
         errors += check( "libc loadBundle", [libc loadBundle] == YES);
         errors += check( "libc isLoaded", [libc isLoaded] == YES);

         sym = [libc lookupSymbolUTF8String:"strlen"];
         errors += check( "libc strlen lookup", sym != NULL);

         errors += check( "libc unloadBundle", [libc unloadBundle] == YES);
         errors += check( "libc not loaded", [libc isLoaded] == NO);
      }
      else
         mulle_printf( "libc bundle: SKIP (libc not found)\n");
   }
#endif

   return( errors ? 1 : 0);
}
