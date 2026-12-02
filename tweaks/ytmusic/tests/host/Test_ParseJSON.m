// The one tolerant parser that turns a language model's answer into a JSON object (it used to be two copies, in the title normaliser and the
// description extractor). A model wraps its answer in a fenced block or in prose, and a brace inside a string must not end the object early.
#import "YTMUTestKit.h"
#import "Lyrics/YTMULyricsTypes.h"

YTMU_TEST(ParseJSON_plainObject) {
    NSDictionary *d = YTMULyricsParseJSONObject(@"{\"title\":\"Song\",\"n\":2}");
    YTMU_ASSERT_EQ_STR(d[@"title"], @"Song");
    YTMU_ASSERT([d[@"n"] integerValue] == 2, "number lost");
}

YTMU_TEST(ParseJSON_fencedWithLanguageTag_andNoNewlineAfterIt) {
    YTMU_ASSERT_EQ_STR(YTMULyricsParseJSONObject(@"```json\n{\"a\":\"b\"}\n```")[@"a"], @"b");
    YTMU_ASSERT_EQ_STR(YTMULyricsParseJSONObject(@"```json{\"a\":\"b\"}```")[@"a"], @"b");
}

YTMU_TEST(ParseJSON_proseAroundTheObject) {
    NSDictionary *d = YTMULyricsParseJSONObject(@"Here is the JSON: {\"a\":\"b\"} Hope that helps!");
    YTMU_ASSERT_EQ_STR(d[@"a"], @"b");
}

YTMU_TEST(ParseJSON_braceInsideAStringDoesNotEndTheObject) {
    NSDictionary *d = YTMULyricsParseJSONObject(@"Result: {\"a\":\"x } y\"} trailing } words");
    YTMU_ASSERT_EQ_STR(d[@"a"], @"x } y");
}

YTMU_TEST(ParseJSON_nothingUsable_isNil) {
    YTMU_ASSERT(YTMULyricsParseJSONObject(nil) == nil, "nil in, nil out");
    YTMU_ASSERT(YTMULyricsParseJSONObject(@"") == nil, "empty");
    YTMU_ASSERT(YTMULyricsParseJSONObject(@"no braces at all") == nil, "no object");
    YTMU_ASSERT(YTMULyricsParseJSONObject(@"[1,2,3]") == nil, "an array is not an object");
}
