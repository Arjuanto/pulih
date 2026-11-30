/// Names of cached photo files that are still referenced by report payloads.
Set<String> referencedCacheFiles(Iterable<Map<String, dynamic>> payloads) {
  final keep = <String>{};
  for (final payload in payloads) {
    for (final photo in (payload['photos'] as List? ?? [])) {
      if (photo is String) keep.add(photo);
    }
    for (final activity in (payload['activities'] as List? ?? [])) {
      final id = activity['id'];
      if (id is String) {
        keep.add('$id-before');
        keep.add('$id-after');
      }
    }
  }

  return keep;
}
