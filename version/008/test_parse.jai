//test_parse.jai
// 12 April 2026

DEVELOPER :: true;

#run {
	log("Running tests\n");
	browser_parse("assets/content/empty.clip");
}

#import "Basic";
#load "src/engine.jai";
#load "src/browser.jai";
