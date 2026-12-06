CREATE SEQUENCE seq_direktor  START 1;
CREATE SEQUENCE seq_radnik    START 1;
CREATE SEQUENCE seq_put       START 1;
CREATE SEQUENCE seq_masina    START 1;
CREATE SEQUENCE seq_materijal START 1;
CREATE SEQUENCE seq_isporuka  START 1;
CREATE SEQUENCE seq_civil     START 1;

CREATE TABLE Direktor (
    dir_ID   INTEGER PRIMARY KEY DEFAULT nextval('seq_direktor'),
    ime      VARCHAR(30) NOT NULL,
    prezime  VARCHAR(30) NOT NULL
);

CREATE TABLE Radnik (
    r_ID              INTEGER PRIMARY KEY DEFAULT nextval('seq_radnik'),
    dir_ID            INTEGER NOT NULL REFERENCES Direktor(dir_ID),
    ime               VARCHAR(30) NOT NULL,
    prezime           VARCHAR(30) NOT NULL,
    plata             DECIMAL(10,2) NOT NULL CHECK (plata > 0),
    datum_zaposlenja  DATE NOT NULL
);

CREATE TABLE Vozac (
    r_ID        INTEGER PRIMARY KEY REFERENCES Radnik(r_ID),
    kategorija  VARCHAR(5) NOT NULL CHECK (kategorija IN ('B', 'C', 'CE', 'D'))
);

CREATE TABLE Fizikalac (
    r_ID          INTEGER PRIMARY KEY REFERENCES Radnik(r_ID),
    specijalnost  VARCHAR(30) NOT NULL
);

CREATE TABLE Put (
    put_ID      INTEGER PRIMARY KEY DEFAULT nextval('seq_put'),
    naziv       VARCHAR(50) NOT NULL,
    tip_puta    VARCHAR(20) NOT NULL CHECK (tip_puta IN ('autoput', 'magistralni', 'regionalni', 'lokalni')),
    stanje      VARCHAR(4)  NOT NULL CHECK (stanje IN ('nov', 'star')),
    duzina_km   DECIMAL(6,2) NOT NULL CHECK (duzina_km > 0)
);

CREATE TABLE Gradi (
    r_ID           INTEGER NOT NULL REFERENCES Radnik(r_ID),
    put_ID         INTEGER NOT NULL REFERENCES Put(put_ID),
    datum_pocetka  DATE    NOT NULL,
    broj_sati      INTEGER NOT NULL DEFAULT 0 CHECK (broj_sati >= 0),
    PRIMARY KEY (r_ID, put_ID)
);

CREATE TABLE Masina (
    masina_ID     INTEGER PRIMARY KEY DEFAULT nextval('seq_masina'),
    naziv         VARCHAR(40) NOT NULL,
    tip           VARCHAR(20) NOT NULL,
    cena_po_satu  DECIMAL(8,2) NOT NULL CHECK (cena_po_satu >= 0)
);

CREATE TABLE Koristi_masinu (
    r_ID       INTEGER NOT NULL,
    put_ID     INTEGER NOT NULL,
    masina_ID  INTEGER NOT NULL REFERENCES Masina(masina_ID),
    sati_rada  INTEGER NOT NULL CHECK (sati_rada > 0),
    PRIMARY KEY (r_ID, put_ID, masina_ID),
    FOREIGN KEY (r_ID, put_ID) REFERENCES Gradi(r_ID, put_ID)
);

CREATE TABLE Materijal (
    materijal_ID   INTEGER PRIMARY KEY DEFAULT nextval('seq_materijal'),
    naziv          VARCHAR(40) NOT NULL,
    jedinica_mere  VARCHAR(10) NOT NULL,
    cena           DECIMAL(10,2) NOT NULL CHECK (cena >= 0),
    stanje_zaliha  DECIMAL(12,2) NOT NULL CHECK (stanje_zaliha >= 0)
);

CREATE TABLE Isporuka (
    isporuka_ID  INTEGER PRIMARY KEY DEFAULT nextval('seq_isporuka'),
    r_ID         INTEGER NOT NULL REFERENCES Vozac(r_ID),
    put_ID       INTEGER NOT NULL REFERENCES Put(put_ID),
    datum        DATE    NOT NULL,
    status       VARCHAR(12) NOT NULL DEFAULT 'aktivna' CHECK (status IN ('aktivna', 'stornirana'))
);

CREATE TABLE Stavka_isporuke (
    isporuka_ID   INTEGER NOT NULL REFERENCES Isporuka(isporuka_ID),
    redni_br      INTEGER NOT NULL CHECK (redni_br > 0),
    materijal_ID  INTEGER NOT NULL REFERENCES Materijal(materijal_ID),
    kolicina      DECIMAL(12,2) NOT NULL CHECK (kolicina > 0),
    PRIMARY KEY (isporuka_ID, redni_br)
);

CREATE TABLE Civil (
    civil_ID  INTEGER PRIMARY KEY DEFAULT nextval('seq_civil'),
    ime       VARCHAR(30) NOT NULL,
    prezime   VARCHAR(30) NOT NULL
);

CREATE TABLE Vozilo (
    reg_tablice  VARCHAR(12) PRIMARY KEY,
    civil_ID     INTEGER NOT NULL REFERENCES Civil(civil_ID),
    marka        VARCHAR(20) NOT NULL,
    tip          VARCHAR(15) NOT NULL CHECK (tip IN ('automobil', 'motocikl', 'kamion', 'autobus'))
);

CREATE TABLE Prolazi (
    reg_tablice      VARCHAR(12) NOT NULL REFERENCES Vozilo(reg_tablice),
    put_ID           INTEGER     NOT NULL REFERENCES Put(put_ID),
    vreme_prolaska   TIMESTAMP   NOT NULL,
    PRIMARY KEY (reg_tablice, put_ID, vreme_prolaska)
);

CREATE TABLE Prolazi_odbijeni (
    red             INTEGER NOT NULL,
    tablica         VARCHAR,
    deonica         VARCHAR,
    vreme_snimanja  VARCHAR,
    razlog          VARCHAR NOT NULL,
    ucitano         TIMESTAMP NOT NULL DEFAULT current_timestamp
);