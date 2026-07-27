/// This file defines the deeply normalized SQLite schema for the Worship Content Engine.
/// It enforces the separation of Content, Metadata, Sections, Collections, History, Media, and Arrangements.

class SchemaDefinition {
  static const List<String> createTables = [
    '''
    CREATE TABLE content (
      id TEXT PRIMARY KEY,
      parent_id TEXT, 
      title TEXT NOT NULL,
      type TEXT NOT NULL, 
      language TEXT NOT NULL,
      created_at TEXT NOT NULL,
      modified_at TEXT NOT NULL,
      FOREIGN KEY (parent_id) REFERENCES content(id) ON DELETE SET NULL
    );
    ''',
    '''
    CREATE TABLE content_metadata (
      content_id TEXT PRIMARY KEY,
      copyright TEXT,
      ccli TEXT,
      default_key TEXT,
      default_bpm INTEGER,
      preferred_font TEXT,
      notes TEXT,
      tags_raw TEXT, 
      themes_raw TEXT, 
      FOREIGN KEY (content_id) REFERENCES content(id) ON DELETE CASCADE
    );
    ''',
    '''
    CREATE TABLE content_sections (
      id TEXT PRIMARY KEY,
      content_id TEXT NOT NULL,
      section_type TEXT NOT NULL, 
      name TEXT NOT NULL, 
      content_raw TEXT NOT NULL, 
      sort_order INTEGER NOT NULL,
      repeat_count INTEGER DEFAULT 1,
      FOREIGN KEY (content_id) REFERENCES content(id) ON DELETE CASCADE
    );
    ''',
    // --- NEW: DYNAMIC ARRANGEMENTS TABLES ---
    '''
    CREATE TABLE content_arrangements (
      id TEXT PRIMARY KEY,
      content_id TEXT NOT NULL,
      name TEXT NOT NULL,
      is_master INTEGER DEFAULT 0,
      FOREIGN KEY (content_id) REFERENCES content(id) ON DELETE CASCADE
    );
    ''',
    '''
    CREATE TABLE arrangement_sections (
      id TEXT PRIMARY KEY,
      arrangement_id TEXT NOT NULL,
      section_id TEXT NOT NULL,
      sort_order INTEGER NOT NULL,
      FOREIGN KEY (arrangement_id) REFERENCES content_arrangements(id) ON DELETE CASCADE,
      FOREIGN KEY (section_id) REFERENCES content_sections(id) ON DELETE CASCADE
    );
    ''',
    // ----------------------------------------
    '''
    CREATE TABLE collections (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      collection_type TEXT NOT NULL, 
      created_at TEXT NOT NULL
    );
    ''',
    '''
    CREATE TABLE collection_items (
      id TEXT PRIMARY KEY,
      collection_id TEXT NOT NULL,
      content_id TEXT NOT NULL,
      sort_order INTEGER NOT NULL,
      FOREIGN KEY (collection_id) REFERENCES collections(id) ON DELETE CASCADE,
      FOREIGN KEY (content_id) REFERENCES content(id) ON DELETE CASCADE
    );
    ''',
    '''
    CREATE TABLE history (
      id TEXT PRIMARY KEY,
      content_id TEXT NOT NULL,
      presented_at TEXT NOT NULL,
      context_type TEXT, 
      FOREIGN KEY (content_id) REFERENCES content(id) ON DELETE CASCADE
    );
    ''',
    '''
    CREATE TABLE content_media (
      id TEXT PRIMARY KEY,
      content_id TEXT NOT NULL,
      media_type TEXT NOT NULL, 
      file_path TEXT NOT NULL,
      is_background INTEGER NOT NULL DEFAULT 0, 
      created_at TEXT NOT NULL,
      FOREIGN KEY (content_id) REFERENCES content(id) ON DELETE CASCADE
    );
    '''
  ];

  static const List<String> createIndices = [
    'CREATE INDEX idx_content_parent ON content(parent_id);',
    'CREATE INDEX idx_content_type ON content(type);',
    'CREATE INDEX idx_sections_content ON content_sections(content_id);',
    'CREATE INDEX idx_arrangements_content ON content_arrangements(content_id);', // NEW
    'CREATE INDEX idx_history_content ON history(content_id);',
    'CREATE INDEX idx_history_date ON history(presented_at);',
    'CREATE INDEX idx_media_content ON content_media(content_id);',
  ];
}