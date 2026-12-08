#import <MulleObjCBundleFoundation/MulleObjCBundleFoundation.h>

#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#include <stdlib.h>
#include <stdio.h>


static int   check( char *label, BOOL flag)
{
   mulle_printf( "%s: %s\n", label, flag ? "OK" : "FAIL");
   return( flag ? 0 : 1);
}


//
// Creates <root>/share/demo/data.txt and <root>/share/demo/extra/info.txt
// and returns the root (caller frees).
//
static void   touch( char *path)
{
   FILE   *fp;

   fp = fopen( path, "w");
   if( fp)
      fclose( fp);
}


static char   *make_fixture( void)
{
   char   template[] = "/tmp/mullebundleXXXXXX";
   char   *root;
   char   path[ 256];

   root = mkdtemp( template);
   if( ! root)
      return( NULL);
   root = strdup( root);

   snprintf( path, sizeof( path), "%s/share", root);
   mkdir( path, 0755);
   snprintf( path, sizeof( path), "%s/share/demo", root);
   mkdir( path, 0755);
   snprintf( path, sizeof( path), "%s/share/demo/data.txt", root);
   touch( path);

   snprintf( path, sizeof( path), "%s/share/demo/extra", root);
   mkdir( path, 0755);
   snprintf( path, sizeof( path), "%s/share/demo/extra/info.txt", root);
   touch( path);

   return( root);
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
}


int   main( int argc, char *argv[])
{
   char   *root;
   int    errors;

   errors = 0;

   root = make_fixture();
   if( root)
   {
      errors += test_resource_lookup( root);
      errors += test_lib_prefix( root);
      free( root);
   }
   else
      mulle_printf( "fixture: SKIP\n");

   errors += test_double_load();

   return( errors ? 1 : 0);
}
