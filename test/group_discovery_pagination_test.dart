import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:spot365/providers/group_search_provider.dart';

Map<String, dynamic> page(int first, {String? next, String? previous, int count=20}) => {
  'data': List.generate(count, (i) => {'id': first+i, 'name': 'Group ${first+i}'}),
  'next_cursor': next, 'previous_cursor': previous,
};

void main() {
  test('blank and single-character searches make no network calls', () async {
    var calls=0;
    final provider=GroupSearcProvider(debounceDuration:Duration.zero,
      loader:({required token, required query, cursor})async{calls++;return page(1);});
    addTearDown(provider.dispose);
    await provider.searchGroups('', 'test');
    await provider.searchGroups('N', 'test');
    expect(calls,0);
    expect(provider.groups,isEmpty);
  });

  test('cursor navigation replaces the page and keeps at most 20 records', () async {
    final provider=GroupSearcProvider(debounceDuration:Duration.zero,
      loader:({required token, required query, cursor})async{
        expect(query,'Nagpur');
        if(cursor=='next')return page(21,previous:'back',next:'next2');
        return page(1,next:'next',count:50);
      });
    addTearDown(provider.dispose);
    await provider.searchGroups(' Nagpur ', 'test');
    expect(provider.groups.length,20);
    await provider.loadMore();
    expect(provider.groups.length,20);
    expect(provider.groups.first['id'],21);
    expect(provider.pageNumber,2);
    await provider.previousPage();
    expect(provider.groups.first['id'],1);
    expect(provider.pageNumber,1);
  });

  test('late results cannot overwrite a newer search', () async {
    final old=Completer<Map<String,dynamic>>();
    final started=Completer<void>();
    final provider=GroupSearcProvider(debounceDuration:Duration.zero,
      loader:({required token,required query,cursor})async{
        if(query=='old'){started.complete();return old.future;}
        return page(100);
      });
    addTearDown(provider.dispose);
    final pending=provider.searchGroups('old','test');
    await started.future;
    await provider.searchGroups('new','test');
    old.complete(page(1));
    await pending;
    expect(provider.query,'new');
    expect(provider.groups.first['id'],100);
  });

  test('paging failure stays on current page and retries the same cursor', () async {
    var fail=true;
    final provider=GroupSearcProvider(debounceDuration:Duration.zero,
      loader:({required token,required query,cursor})async{
        if(cursor==null)return page(1,next:'next');
        if(fail){fail=false;throw Exception('Network issue');}
        return page(21,previous:'back');
      });
    addTearDown(provider.dispose);
    await provider.searchGroups('Nagpur','test');
    await provider.loadMore();
    expect(provider.error,'Network issue');
    expect(provider.groups.first['id'],1);
    expect(provider.pageNumber,1);
    await provider.retry();
    expect(provider.error,isNull);
    expect(provider.groups.first['id'],21);
  });
}
