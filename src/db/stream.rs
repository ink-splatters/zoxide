use std::cmp::Ordering;
use std::iter::Rev;
use std::ops::Range;
use std::path::Path;
use std::{fs, path};

use glob::Pattern;

use crate::db::{Database, Dir, Epoch, Rank};
use crate::util::{self, MONTH};

pub struct Stream<'a> {
    db: &'a mut Database,
    idxs: Rev<Range<usize>>,
    options: StreamOptions,
}

impl<'a> Stream<'a> {
    pub fn new(db: &'a mut Database, options: StreamOptions) -> Self {
        db.sort_by_score_with(options.now, |dir1, score1, dir2, score2| {
            options.compare_scores(&dir1.path, score1, &dir2.path, score2)
        });
        let idxs = (0..db.dirs().len()).rev();
        Stream { db, idxs, options }
    }

    pub fn next(&mut self) -> Option<&Dir<'_>> {
        while let Some(idx) = self.idxs.next() {
            let dir = &self.db.dirs()[idx];

            if !self.filter_by_keywords(&dir.path) {
                continue;
            }

            if !self.filter_by_base_dir(&dir.path) {
                continue;
            }

            if !self.filter_by_exclude(&dir.path) {
                self.db.swap_remove(idx);
                continue;
            }

            // Exists queries are slow, this should always be checked last.
            if !self.filter_by_exists(&dir.path) {
                if dir.last_accessed < self.options.ttl {
                    self.db.swap_remove(idx);
                }
                continue;
            }

            let dir = &self.db.dirs()[idx];
            return Some(dir);
        }

        None
    }

    fn filter_by_base_dir(&self, path: &str) -> bool {
        match &self.options.base_dir {
            Some(base_dir) => Path::new(path).starts_with(base_dir),
            None => true,
        }
    }

    fn filter_by_exclude(&self, path: &str) -> bool {
        !self.options.exclude.iter().any(|pattern| pattern.matches(path))
    }

    fn filter_by_exists(&self, path: &str) -> bool {
        if !self.options.exists {
            return true;
        }

        // The logic here is reversed - if we resolve symlinks when adding entries to
        // the database, we should not return symlinks when querying from
        // the database.
        let resolver =
            if self.options.resolve_symlinks { fs::symlink_metadata } else { fs::metadata };
        resolver(path).map(|metadata| metadata.is_dir()).unwrap_or_default()
    }

    fn filter_by_keywords(&self, path: &str) -> bool {
        self.options.match_keywords(path).is_match()
    }
}

#[derive(Clone, Copy, Debug, Eq, Ord, PartialEq, PartialOrd)]
enum KeywordMatch {
    None,
    Substring,
    Exact,
}

impl KeywordMatch {
    fn is_match(self) -> bool {
        self != KeywordMatch::None
    }
}

impl StreamOptions {
    fn compare_scores(&self, path1: &str, score1: Rank, path2: &str, score2: Rank) -> Ordering {
        let match1 = self.match_keywords(path1);
        let match2 = self.match_keywords(path2);

        match1.cmp(&match2).then_with(|| score1.total_cmp(&score2))
    }

    fn match_keywords(&self, path: &str) -> KeywordMatch {
        let (keywords_last, keywords) = match self.keywords.split_last() {
            Some(split) => split,
            None => return KeywordMatch::Substring,
        };

        let path = util::to_lowercase(path);
        let mut path = path.as_str();
        match path.rfind(keywords_last) {
            Some(idx) => {
                if path[idx + keywords_last.len()..].contains(path::is_separator) {
                    return KeywordMatch::None;
                }
                let last_keyword_match = if Self::is_exact_component_match(path, idx, keywords_last)
                {
                    KeywordMatch::Exact
                } else {
                    KeywordMatch::Substring
                };
                path = &path[..idx];
                for keyword in keywords.iter().rev() {
                    match path.rfind(keyword) {
                        Some(idx) => path = &path[..idx],
                        None => return KeywordMatch::None,
                    }
                }
                last_keyword_match
            }
            None => KeywordMatch::None,
        }
    }

    fn is_exact_component_match(path: &str, idx: usize, keyword: &str) -> bool {
        !keyword.contains(path::is_separator)
            && idx + keyword.len() == path.len()
            && match path[..idx].chars().next_back() {
                Some(ch) => path::is_separator(ch),
                None => true,
            }
    }
}

pub struct StreamOptions {
    /// The current time.
    now: Epoch,

    /// Only directories matching these keywords will be returned.
    keywords: Vec<String>,

    /// Directories that match any of these globs will be lazily removed.
    exclude: Vec<Pattern>,

    /// Directories will only be returned if they exist on the filesystem.
    exists: bool,

    /// Whether to resolve symlinks when checking if a directory exists.
    resolve_symlinks: bool,

    /// Directories that do not exist and haven't been accessed since TTL will
    /// be lazily removed.
    ttl: Epoch,

    /// Only return directories within this parent directory
    /// Does not check if the path exists
    base_dir: Option<String>,
}

impl StreamOptions {
    pub fn new(now: Epoch) -> Self {
        StreamOptions {
            now,
            keywords: Vec::new(),
            exclude: Vec::new(),
            exists: false,
            resolve_symlinks: false,
            ttl: now.saturating_sub(3 * MONTH),
            base_dir: None,
        }
    }

    pub fn with_keywords<I>(mut self, keywords: I) -> Self
    where
        I: IntoIterator,
        I::Item: AsRef<str>,
    {
        self.keywords = keywords.into_iter().map(util::to_lowercase).collect();
        self
    }

    pub fn with_exclude(mut self, exclude: Vec<Pattern>) -> Self {
        self.exclude = exclude;
        self
    }

    pub fn with_exists(mut self, exists: bool) -> Self {
        self.exists = exists;
        self
    }

    pub fn with_resolve_symlinks(mut self, resolve_symlinks: bool) -> Self {
        self.resolve_symlinks = resolve_symlinks;
        self
    }

    pub fn with_base_dir(mut self, base_dir: Option<String>) -> Self {
        self.base_dir = base_dir;
        self
    }
}

#[cfg(test)]
mod tests {
    use std::path::PathBuf;

    use rstest::rstest;

    use super::*;

    #[rstest]
    // Case normalization
    #[case(&["fOo", "bAr"], "/foo/bar", true)]
    // Last component
    #[case(&["ba"], "/foo/bar", true)]
    #[case(&["fo"], "/foo/bar", false)]
    // Slash as suffix
    #[case(&["foo/"], "/foo", false)]
    #[case(&["foo/"], "/foo/bar", true)]
    #[case(&["foo/"], "/foo/bar/baz", false)]
    #[case(&["foo", "/"], "/foo", false)]
    #[case(&["foo", "/"], "/foo/bar", true)]
    #[case(&["foo", "/"], "/foo/bar/baz", true)]
    // Split components
    #[case(&["/", "fo", "/", "ar"], "/foo/bar", true)]
    #[case(&["oo/ba"], "/foo/bar", true)]
    // Overlap
    #[case(&["foo", "o", "bar"], "/foo/bar", false)]
    #[case(&["/foo/", "/bar"], "/foo/bar", false)]
    #[case(&["/foo/", "/bar"], "/foo/baz/bar", true)]
    fn query(#[case] keywords: &[&str], #[case] path: &str, #[case] is_match: bool) {
        let db = &mut Database::new(PathBuf::new(), Vec::new(), |_| Vec::new(), false);
        let options = StreamOptions::new(0).with_keywords(keywords.iter());
        let stream = Stream::new(db, options);
        assert_eq!(is_match, stream.filter_by_keywords(path));
    }

    #[test]
    fn exact_last_component_match_wins_over_higher_scored_substring() {
        let now = 1;
        let db = &mut Database::new(PathBuf::new(), Vec::new(), |_| Vec::new(), false);
        db.add_unchecked("/dev/xpkgs", 1.0, now);
        db.add_unchecked("/dev/nixpkgs", 1000.0, now);

        let options = StreamOptions::new(now).with_keywords(["xpkgs"]);
        let mut stream = Stream::new(db, options);

        assert_eq!(stream.next().unwrap().path, "/dev/xpkgs");
    }

    #[rstest]
    #[case("/dev/xpkgs", 0.5)]
    #[case("/dev/other/xpkgs", 20.0)]
    fn frecency_breaks_ties_within_exact_last_component_matches(
        #[case] expected: &str,
        #[case] second_rank: Rank,
    ) {
        let now = 1;
        let db = &mut Database::new(PathBuf::new(), Vec::new(), |_| Vec::new(), false);
        db.add_unchecked("/dev/xpkgs", 1.0, now);
        db.add_unchecked("/dev/other/xpkgs", second_rank, now);

        let options = StreamOptions::new(now).with_keywords(["xpkgs"]);
        let mut stream = Stream::new(db, options);

        assert_eq!(stream.next().unwrap().path, expected);
    }

    #[test]
    fn exact_last_component_match_applies_after_prior_keywords_match() {
        let now = 1;
        let db = &mut Database::new(PathBuf::new(), Vec::new(), |_| Vec::new(), false);
        db.add_unchecked("/dev/work/xpkgs", 1.0, now);
        db.add_unchecked("/dev/work/nixpkgs", 1000.0, now);

        let options = StreamOptions::new(now).with_keywords(["work", "xpkgs"]);
        let mut stream = Stream::new(db, options);

        assert_eq!(stream.next().unwrap().path, "/dev/work/xpkgs");
    }

    #[test]
    fn exact_last_component_match_does_not_change_filtering() {
        let db = &mut Database::new(PathBuf::new(), Vec::new(), |_| Vec::new(), false);
        let options = StreamOptions::new(0).with_keywords(["xpkgs"]);
        let stream = Stream::new(db, options);

        assert!(stream.filter_by_keywords("/dev/xpkgs"));
        assert!(stream.filter_by_keywords("/dev/nixpkgs"));
        assert!(!stream.filter_by_keywords("/dev/xpkgs/module"));
    }
}
