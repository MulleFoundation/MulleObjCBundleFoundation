#import <MulleObjCBundleFoundation/MulleObjCBundleFoundation.h>
#import <MulleObjCBundleFoundation/MulleBundle-Private.h>

#include <string.h>


static int   expect( char *label, char *got, char *want)
{
   int   ok;

   ok = 0;
   if( got && want)
      ok = strcmp( got, want) == 0;
   else
      ok = (got == want);

   mulle_printf( "%s: %s", label, ok ? "OK" : "FAIL");
   if( ! ok)
      mulle_printf( " (got \"%s\" want \"%s\")", got ? got : "(null)", want ? want : "(null)");
   mulle_printf( "\n");
   return( ok ? 0 : 1);
}


int   main( int argc, char *argv[])
{
   int   errors;

   errors = 0;

   // path join
   errors += expect( "join a/b", MulleBundlePathJoinUTF8String( "a", "b"), "a/b");
   errors += expect( "join a/ + b", MulleBundlePathJoinUTF8String( "a/", "b"), "a/b");
   errors += expect( "join a + NULL", MulleBundlePathJoinUTF8String( "a", NULL), "a");
   errors += expect( "join NULL + b", MulleBundlePathJoinUTF8String( NULL, "b"), NULL);

   // append extension
   errors += expect( "append name.ext", MulleBundlePathAppendExtensionUTF8String( "name", "txt"), "name.txt");
   errors += expect( "append name + NULL", MulleBundlePathAppendExtensionUTF8String( "name", NULL), "name");
   errors += expect( "append name + empty", MulleBundlePathAppendExtensionUTF8String( "name", ""), "name");
   errors += expect( "append NULL + txt", MulleBundlePathAppendExtensionUTF8String( NULL, "txt"), NULL);

   // delete last component
   errors += expect( "delete /a/b/c", MulleBundlePathDeleteLastComponentUTF8String( "/a/b/c"), "/a/b");
   errors += expect( "delete /a/b/", MulleBundlePathDeleteLastComponentUTF8String( "/a/b/"), "/a");
   errors += expect( "delete /a", MulleBundlePathDeleteLastComponentUTF8String( "/a"), "/");
   errors += expect( "delete a", MulleBundlePathDeleteLastComponentUTF8String( "a"), ".");
   errors += expect( "delete NULL", MulleBundlePathDeleteLastComponentUTF8String( NULL), NULL);

   // delete extension
   errors += expect( "delete a/b.txt", MulleBundlePathDeleteExtensionUTF8String( "/a/b.txt"), "/a/b");
   errors += expect( "delete a/b", MulleBundlePathDeleteExtensionUTF8String( "/a/b"), "/a/b");
   errors += expect( "delete NULL ext", MulleBundlePathDeleteExtensionUTF8String( NULL), NULL);

   // last component
   errors += expect( "last /a/b/c", MulleBundlePathLastComponentUTF8String( "/a/b/c"), "c");
   errors += expect( "last c", MulleBundlePathLastComponentUTF8String( "c"), "c");
   errors += expect( "last NULL", MulleBundlePathLastComponentUTF8String( NULL), NULL);

   return( errors ? 1 : 0);
}
