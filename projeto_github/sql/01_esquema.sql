-- 01_esquema.sql: cria as tabelas (aula 8: CREATE TABLE, chaves, NOT NULL, DEFAULT)
-- Apaga primeiro as tabelas que dependem de outras.
DROP TABLE IF EXISTS artigo_area;
DROP TABLE IF EXISTS artigo_pontuacao;
DROP TABLE IF EXISTS artigo_pendente;
DROP TABLE IF EXISTS artigo_revista;
DROP TABLE IF EXISTS artigo;
DROP TABLE IF EXISTS revista_area_pmax;
DROP TABLE IF EXISTS revista_pmax;
DROP TABLE IF EXISTS ranking;
DROP TABLE IF EXISTS area_ano_n;
DROP TABLE IF EXISTS revista_categoria;
DROP TABLE IF EXISTS revista_issn;
DROP TABLE IF EXISTS revista;
DROP TABLE IF EXISTS ranking_cru;
DROP TABLE IF EXISTS categoria_cru;
DROP TABLE IF EXISTS issn_cru;
DROP TABLE IF EXISTS revista_cru;

-- Tabelas cruas: o R grava aqui o que leu das planilhas.
CREATE TABLE revista_cru (sourceid INTEGER, titulo TEXT, titulo_norm TEXT);
CREATE TABLE issn_cru (sourceid INTEGER, issn TEXT);
CREATE TABLE categoria_cru (sourceid INTEGER, ano INTEGER, categoria TEXT, quartil TEXT);
-- a chave (area, ano, sjr, sourceid) cria um índice que acelera muito a contagem do percentil
CREATE TABLE ranking_cru (
  sourceid INTEGER NOT NULL,
  area     TEXT    NOT NULL,
  ano      INTEGER NOT NULL,
  sjr      REAL    NOT NULL,
  PRIMARY KEY (area, ano, sjr, sourceid)
);

-- Tabelas das revistas
CREATE TABLE revista (
  sourceid    INTEGER PRIMARY KEY,
  titulo      TEXT NOT NULL,
  titulo_norm TEXT
);

CREATE TABLE revista_issn (
  issn     TEXT    NOT NULL,
  sourceid INTEGER NOT NULL,
  PRIMARY KEY (issn, sourceid),
  FOREIGN KEY (sourceid) REFERENCES revista (sourceid)
);

CREATE TABLE revista_categoria (
  sourceid  INTEGER NOT NULL,
  ano       INTEGER NOT NULL,
  categoria TEXT    NOT NULL,
  quartil   TEXT,
  PRIMARY KEY (sourceid, ano, categoria),
  FOREIGN KEY (sourceid) REFERENCES revista (sourceid)
);

-- quantas revistas há em cada área e ano (o "n" do percentil)
CREATE TABLE area_ano_n (
  area TEXT    NOT NULL,
  ano  INTEGER NOT NULL,
  n    INTEGER NOT NULL,
  PRIMARY KEY (area, ano)
);

CREATE TABLE ranking (
  area      TEXT    NOT NULL,
  ano       INTEGER NOT NULL,
  sourceid  INTEGER NOT NULL,
  sjr       REAL    NOT NULL DEFAULT 0,
  percentil REAL    NOT NULL,
  PRIMARY KEY (area, ano, sourceid),
  FOREIGN KEY (sourceid) REFERENCES revista (sourceid)
);

CREATE TABLE revista_area_pmax (
  sourceid INTEGER NOT NULL,
  area     TEXT    NOT NULL,
  pmax     REAL    NOT NULL,
  PRIMARY KEY (sourceid, area),
  FOREIGN KEY (sourceid) REFERENCES revista (sourceid)
);

CREATE TABLE revista_pmax (
  sourceid INTEGER PRIMARY KEY,
  pmax     REAL NOT NULL,
  FOREIGN KEY (sourceid) REFERENCES revista (sourceid)
);

-- Tabelas do docente: cada pessoa no site tem uma "sessao"; ao sair, as linhas dela são apagadas.
CREATE TABLE artigo (
  id_artigo      INTEGER PRIMARY KEY,
  sessao         TEXT NOT NULL,
  titulo         TEXT,
  ano            INTEGER,
  periodico      TEXT,
  issn           TEXT,
  periodico_norm TEXT
);

CREATE TABLE artigo_revista (
  sessao    TEXT    NOT NULL,
  id_artigo INTEGER NOT NULL,
  sourceid  INTEGER NOT NULL,
  via       TEXT    NOT NULL,
  PRIMARY KEY (id_artigo, sourceid),
  FOREIGN KEY (id_artigo) REFERENCES artigo (id_artigo),
  FOREIGN KEY (sourceid)  REFERENCES revista (sourceid)
);

CREATE TABLE artigo_pendente (
  sessao    TEXT    NOT NULL,
  id_artigo INTEGER PRIMARY KEY,
  FOREIGN KEY (id_artigo) REFERENCES artigo (id_artigo)
);

CREATE TABLE artigo_pontuacao (
  sessao    TEXT    NOT NULL,
  id_artigo INTEGER PRIMARY KEY,
  p         REAL    NOT NULL,
  FOREIGN KEY (id_artigo) REFERENCES artigo (id_artigo)
);

CREATE TABLE artigo_area (
  sessao    TEXT    NOT NULL,
  id_artigo INTEGER NOT NULL,
  area      TEXT    NOT NULL,
  p         REAL    NOT NULL,
  PRIMARY KEY (id_artigo, area),
  FOREIGN KEY (id_artigo) REFERENCES artigo (id_artigo)
);
