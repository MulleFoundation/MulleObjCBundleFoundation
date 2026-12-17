#import <MulleObjCBundleFoundation/MulleObjCBundleFoundation.h>

#include <string.h>
#include <stdlib.h>
#include <stdio.h>


static int   check( char *label, BOOL flag)
{
   mulle_printf( "%s: %s\n", label, flag ? "OK" : "FAIL");
   return( flag ? 0 : 1);
}


static int   test_resource_lookup( char *root)
{
   MulleBundle   *bundle;
   char          *found;
   char          exe[ 256];
   int           errors;

   errors = 0;

   //
   // Pretend <root>/bin/demo is our executable so resourcePath
   // becomes <root>/share/demo
   //
   snprintf( exe, sizeof( exe), "%s/bin/demo", root);
   bundle = [[[MulleBundle alloc] initWithPathUTF8String:exe] autorelease];
   [bundle setExecutablePathUTF8String:exe];

   found = [bundle resourcePathUTF8String];
   {
      char   want[ 256];

      snprintf( want, sizeof( want), "%s/share/demo", root);
      errors += check( "resourcePath layout", found && strcmp( found, want) == 0);
   }

   found = [bundle pathForResourceUTF8String:"data"
                                      ofType:"txt"
                                 inDirectory:NULL];
   {
      char   want[ 256];

      snprintf( want, sizeof( want), "%s/share/demo/data.txt", root);
      errors += check( "pathForResource top", found && strcmp( found, want) == 0);
   }

   found = [bundle pathForResourceUTF8String:"info"
                                      ofType:"txt"
                                 inDirectory:"extra"];
   {
      char   want[ 256];

      snprintf( want, sizeof( want), "%s/share/demo/extra/info.txt", root);
      errors += check( "pathForResource subdir", found && strcmp( found, want) == 0);
   }

   found = [bundle pathForResourceUTF8String:"data"
                                      ofType:"bin"
                                 inDirectory:NULL];
   errors += check( "pathForResource wrong type", found == NULL);

   return( errors);
}


static int   test_lib_prefix( char *root)
{
   MulleBundle   *bundle;
   char          *found;
   char          exe[ 256];
   char          want[ 256];
   int           errors;

   errors = 0;

   //
   // A shared library <root>/lib/libdemo.so should map to
   // <root>/share/demo (lib prefix and .so stripped)
   //
   snprintf( exe, sizeof( exe), "%s/lib/libdemo.so", root);
   bundle = [[[MulleBundle alloc] initWithPathUTF8String:exe] autorelease];
   [bundle setExecutablePathUTF8String:exe];

   found = [bundle resourcePathUTF8String];
   snprintf( want, sizeof( want), "%s/share/demo", root);
   errors += check( "lib prefix resourcePath", found && strcmp( found, want) == 0);

   return( errors);
}


static int   test_double_load( void)
{
#if defined( _WIN32)
   // no portable system DLL here, loading is covered by 20-bundle on POSIX
   return( 0);
#else
   MulleBundle   *libc;
   int           errors;

   errors = 0;

   libc = [[[MulleBundle alloc] initWithPathUTF8String:"/lib/x86_64-linux-gnu/libc.so.6"] autorelease];
   if( ! libc)
      return( 0);  // skip silently if libc path differs

   errors += check( "first load", [libc loadBundle] == YES);
   errors += check( "load again is YES", [libc loadBundle] == YES);
   errors += check( "strlen found", [libc lookupSymbolUTF8String:"strlen"] != NULL);
   errors += check( "missing symbol NULL", [libc lookupSymbolUTF8String:"__nope_not_here"] == NULL);
   errors += check( "unload", [libc unloadBundle] == YES);
   errors += check( "unload again NO", [libc unloadBundle] == NO);

   return( errors);
#endif
}


int   main( int argc, char *argv[])
{
   MulleBundle   *mainBundle;
   char          *root;
   int           errors;

   errors = 0;

   //
   // The fixture is checked in as <root>/share/demo/data.txt and
   // <root>/share/demo/extra/info.txt, where <root> is the directory of this
   // executable. That works on all platforms without mkdtemp/mkdir.
   //
   mainBundle = [MulleBundle mainBundle];
   root       = [mainBundle pathUTF8String];
   if( root)
   {
      errors += test_resource_lookup( root);
      errors += test_lib_prefix( root);
   }
   else
      mulle_printf( "fixture: SKIP\n");

   errors += test_double_load();

   return( errors ? 1 : 0);
}
