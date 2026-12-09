/* =====================================================================
 R3.07 - BUT2 Informatique - IUT Nantes | CORRECTION PEDAGOGIQUE TD2-3-4
 Sources : TD2(1).pdf, TD3(1).pdf, TD4(1).pdf, Cours2-Procedures (1).pdf
 Auteur du cours : N. Hadj-Rabia. Correction proposée, non officielle.

 MODE D'EMPLOI : Oracle SQL Developer, ouvrir ce fichier, F5 (Run Script).
 F9 exécute une instruction sélectionnée ; F5 comprend les /, PRINT, SHOW.
 ATTENTION : CREATE OR REPLACE remplace les objets de même nom et le DDL
 valide implicitement la transaction. Utiliser un schéma de test dédié.
 Le TD1 (DDL officiel) et les squelettes Madoc ne sont pas fournis.
 Hypothèse de colonnes : EMPLOYE(nuempl,nomempl,hebdo,salaire,affect),
 SERVICE(nuserv,nomserv,chef), PROJET(nuproj,nomproj,resp),
 TRAVAIL(nuempl,nuproj,duree), CONCERNE(nuserv,nuproj).
 Adapter HEB DO (écrit HEBDO) si votre colonne réelle est DUREE, et SALAIRE
 si elle est SAL. Les tailles et signatures sont proposées, pas officielles.
 Aucun DROP ni création automatique des tables métier. Les tests de données
 sont commentés. Les règles intertables sont conçues pour les TD en session
 unique ; en concurrence, il faut une stratégie de verrouillage commune.
 ===================================================================== */
SET SERVEROUTPUT ON
SET DEFINE OFF
-- Diagnostic : vérifier les colonnes avant de compiler.
SELECT table_name,column_name,data_type,data_precision,data_scale,data_length
FROM user_tab_columns WHERE table_name IN
('EMPLOYE','SERVICE','PROJET','TRAVAIL','CONCERNE','EMPLOYE_ALERTE')
ORDER BY table_name,column_id;
SELECT table_name,constraint_name,constraint_type,deferrable,deferred
FROM user_constraints WHERE table_name IN
('EMPLOYE','SERVICE','PROJET','TRAVAIL','CONCERNE');
/* Schéma de démonstration FACULTATIF : décommenter uniquement dans un
 schéma vide. Les FK cycliques et celles utilisées par les triggers de
 suppression sont différables. Les PK restent immédiates.
CREATE TABLE service(nuserv NUMBER(4) PRIMARY KEY, nomserv VARCHAR2(50) NOT NULL, chef NUMBER(4) NOT NULL);
CREATE TABLE employe(nuempl NUMBER(4) PRIMARY KEY, nomempl VARCHAR2(50) NOT NULL, hebdo NUMBER(2) NOT NULL CHECK(hebdo BETWEEN 0 AND 35), salaire NUMBER(8,2) NOT NULL CHECK(salaire>=0), affect NUMBER(4) NOT NULL REFERENCES service(nuserv) DEFERRABLE INITIALLY DEFERRED, UNIQUE(nuempl,affect));
ALTER TABLE service ADD CONSTRAINT fk_chef_service FOREIGN KEY(chef,nuserv) REFERENCES employe(nuempl,affect) DEFERRABLE INITIALLY DEFERRED;
CREATE TABLE projet(nuproj NUMBER(4) PRIMARY KEY, nomproj VARCHAR2(50) NOT NULL, resp NUMBER(4) NOT NULL REFERENCES employe(nuempl));
CREATE TABLE travail(nuempl NUMBER(4) REFERENCES employe(nuempl) DEFERRABLE INITIALLY DEFERRED, nuproj NUMBER(4) REFERENCES projet(nuproj) DEFERRABLE INITIALLY DEFERRED, duree NUMBER(2) NOT NULL CHECK(duree>=0), PRIMARY KEY(nuempl,nuproj));
ALTER TABLE projet ADD CONSTRAINT fk_resp_travail FOREIGN KEY(resp,nuproj) REFERENCES travail(nuempl,nuproj) DEFERRABLE INITIALLY DEFERRED;
CREATE TABLE concerne(nuserv NUMBER(4) REFERENCES service(nuserv), nuproj NUMBER(4) REFERENCES projet(nuproj) DEFERRABLE INITIALLY DEFERRED, PRIMARY KEY(nuserv,nuproj));
CREATE TABLE employe_alerte AS SELECT * FROM employe WHERE 1=0;
-- Jeu initial à lancer AVANT les triggers, dans le schéma de démonstration.
INSERT INTO service VALUES(1,'Informatique',10);
INSERT INTO employe VALUES(10,'Chef',35,6000,1);
INSERT INTO employe VALUES(11,'Alice',35,3000,1);
INSERT INTO employe VALUES(12,'Bob',35,2500,1);
INSERT INTO projet VALUES(101,'Alpha',11);
INSERT INTO travail VALUES(11,101,10);
INSERT INTO travail VALUES(12,101,5);
INSERT INTO concerne VALUES(1,101);
COMMIT;
*/
-- =====================================================================
-- TD2 - EXERCICE 1 : TRIGGERS LIGNE
-- Méthode : repérer table, événement, moment, niveau ligne/table.
-- :OLD = avant ; :NEW = après. INSERT n'a pas d'ancienne valeur utile,
-- DELETE n'a pas de nouvelle valeur utile. UPDATE dispose des deux.
-- AFTER ne permet pas de modifier :NEW. BEFORE le permet.
-- Une erreur non interceptée annule l'instruction déclenchante.
-- Pas de COMMIT/ROLLBACK dans un trigger ordinaire.

CREATE OR REPLACE TRIGGER trg_salaire_baisse
AFTER UPDATE OF salaire ON employe
FOR EACH ROW
BEGIN
    IF :NEW.salaire < :OLD.salaire THEN
        RAISE_APPLICATION_ERROR(-20001, 'Diminution du salaire interdite');
    END IF;
END;
/
SHOW ERRORS TRIGGER trg_salaire_baisse

CREATE OR REPLACE TRIGGER trg_hebdo_hausse
AFTER UPDATE OF hebdo ON employe
FOR EACH ROW
BEGIN
    IF :NEW.hebdo > :OLD.hebdo THEN
        RAISE_APPLICATION_ERROR(-20002, 'Augmentation de la duree hebdomadaire interdite');
    END IF;
END;
/
SHOW ERRORS TRIGGER trg_hebdo_hausse

-- TD2 EX2 : triggers table, sans FOR EACH ROW.
-- Le sujet impose DELETE ... NOT IN (SELECT ...).
-- Les FK vers les parents supprimés doivent être différées ; les clés
-- référencées sont non NULL. Les FK chef/resp empêchent la suppression
-- d'un employé responsable ou chef (au plus tard à la validation).
CREATE OR REPLACE TRIGGER trg_suppr_employe
AFTER DELETE ON employe
BEGIN
    DELETE FROM travail WHERE nuempl NOT IN (SELECT nuempl FROM employe);
END;
/
SHOW ERRORS TRIGGER trg_suppr_employe
CREATE OR REPLACE TRIGGER trg_suppr_projet
AFTER DELETE ON projet
BEGIN
    DELETE FROM travail WHERE nuproj NOT IN (SELECT nuproj FROM projet);
    DELETE FROM concerne WHERE nuproj NOT IN (SELECT nuproj FROM projet);
END;
/
SHOW ERRORS TRIGGER trg_suppr_projet

-- TD2 EX3 : rechercher une ligne qui VIOLE la règle, et non une ligne valide.
-- SELECT * INTO v_record utilise %ROWTYPE et respecte la méthode imposée.
-- ROWNUM <= 1 évite ORA-01422 si plusieurs violations existent.
-- NO_DATA_FOUND signifie ici : aucune violation, donc opération autorisée.
-- Trigger table AFTER : évite ORA-04091 (table mutante).
-- A : deux triggers (TRAVAIL insert/update, EMPLOYE insert/update hebdo).
-- Une suppression de travail ne peut accroître la somme si duree >= 0.

CREATE OR REPLACE TRIGGER trg_hebdo_travail
AFTER INSERT OR UPDATE ON travail
DECLARE
    v_invalide employe%ROWTYPE;
BEGIN
    SELECT e.* INTO v_invalide FROM employe e
    WHERE (SELECT SUM(t.duree) FROM travail t WHERE t.nuempl=e.nuempl)>e.hebdo
      AND ROWNUM <= 1;
    RAISE_APPLICATION_ERROR(-20011, 'Somme des heures superieure a hebdo');
EXCEPTION
    WHEN NO_DATA_FOUND THEN NULL; -- aucune ligne en infraction
END;
/
SHOW ERRORS TRIGGER trg_hebdo_travail

CREATE OR REPLACE TRIGGER trg_hebdo_employe
AFTER INSERT OR UPDATE OF hebdo, nuempl ON employe
DECLARE
    v_invalide employe%ROWTYPE;
BEGIN
    SELECT e.* INTO v_invalide FROM employe e
    WHERE (SELECT SUM(t.duree) FROM travail t WHERE t.nuempl=e.nuempl)>e.hebdo
      AND ROWNUM <= 1;
    RAISE_APPLICATION_ERROR(-20011, 'Somme des heures superieure a hebdo');
EXCEPTION
    WHEN NO_DATA_FOUND THEN NULL; -- aucune ligne en infraction
END;
/
SHOW ERRORS TRIGGER trg_hebdo_employe

-- B : une insertion ou un changement de responsable peut créer un quatrième projet.

CREATE OR REPLACE TRIGGER trg_max_resp
AFTER INSERT OR UPDATE OF resp ON projet
DECLARE
    v_invalide employe%ROWTYPE;
BEGIN
    SELECT e.* INTO v_invalide FROM employe e
    WHERE (SELECT COUNT(*) FROM projet p WHERE p.resp=e.nuempl)>3 AND ROWNUM<=1;
    RAISE_APPLICATION_ERROR(-20012, 'Plus de trois projets pour un responsable');
EXCEPTION
    WHEN NO_DATA_FOUND THEN NULL; -- aucune ligne en infraction
END;
/
SHOW ERRORS TRIGGER trg_max_resp

-- C : une insertion ou une modification du service dans CONCERNE.

CREATE OR REPLACE TRIGGER trg_max_concerne
AFTER INSERT OR UPDATE ON concerne
DECLARE
    v_invalide service%ROWTYPE;
BEGIN
    SELECT s.* INTO v_invalide FROM service s
    WHERE (SELECT COUNT(*) FROM concerne c WHERE c.nuserv=s.nuserv)>3 AND ROWNUM<=1;
    RAISE_APPLICATION_ERROR(-20013, 'Service concerne par plus de trois projets');
EXCEPTION
    WHEN NO_DATA_FOUND THEN NULL; -- aucune ligne en infraction
END;
/
SHOW ERRORS TRIGGER trg_max_concerne

-- D/E/F : regroupement possible par table déclenchante (pas un seul
-- trigger ordinaire sur plusieurs tables). Hypothèse E : chaque chef doit
-- gagner strictement plus que tout responsable de projet, même hors service.
-- Si le professeur vise seulement les responsables de son service, ajouter
-- AND r.affect=s.nuserv dans le second EXISTS.
-- Le chef est exclu de D (il ne se compare pas à lui-même). Pour E, la
-- lecture littérale interdit à un chef d'être lui-même responsable de projet.
-- Les deux règles sont regroupées dans les triggers EMPLOYE et SERVICE ;
-- PROJET ne peut modifier que E. Les contraintes différées assurent les FK.
-- D et E sont séparées dans chaque corps pour distinguer leurs SQLCODE.

CREATE OR REPLACE TRIGGER trg_sal_employe
AFTER INSERT OR UPDATE OF salaire, affect, nuempl ON employe
DECLARE v_invalide employe%ROWTYPE;
BEGIN
    BEGIN
        SELECT e.* INTO v_invalide FROM employe e JOIN service s ON s.nuserv=e.affect JOIN employe ch ON ch.nuempl=s.chef
        WHERE e.nuempl<>ch.nuempl AND e.salaire>=ch.salaire AND ROWNUM<=1;
        RAISE_APPLICATION_ERROR(-20014, 'Salaire employe superieur ou egal a celui du chef');
    EXCEPTION WHEN NO_DATA_FOUND THEN NULL;
    END;
    BEGIN
        SELECT r.* INTO v_invalide FROM employe r JOIN projet p ON p.resp=r.nuempl
        WHERE EXISTS (SELECT 1 FROM service s JOIN employe ch ON ch.nuempl=s.chef WHERE r.salaire>=ch.salaire) AND ROWNUM<=1;
        RAISE_APPLICATION_ERROR(-20015, 'Salaire responsable superieur ou egal a celui du chef');
    EXCEPTION WHEN NO_DATA_FOUND THEN NULL;
    END;
END;
/
SHOW ERRORS TRIGGER trg_sal_employe

CREATE OR REPLACE TRIGGER trg_sal_service
AFTER INSERT OR UPDATE OF chef, nuserv ON service
DECLARE v_invalide employe%ROWTYPE;
BEGIN
    BEGIN
        SELECT e.* INTO v_invalide FROM employe e JOIN service s ON s.nuserv=e.affect JOIN employe ch ON ch.nuempl=s.chef
        WHERE e.nuempl<>ch.nuempl AND e.salaire>=ch.salaire AND ROWNUM<=1;
        RAISE_APPLICATION_ERROR(-20014, 'Salaire employe superieur ou egal a celui du chef');
    EXCEPTION WHEN NO_DATA_FOUND THEN NULL;
    END;
    BEGIN
        SELECT r.* INTO v_invalide FROM employe r JOIN projet p ON p.resp=r.nuempl
        WHERE EXISTS (SELECT 1 FROM service s JOIN employe ch ON ch.nuempl=s.chef WHERE r.salaire>=ch.salaire) AND ROWNUM<=1;
        RAISE_APPLICATION_ERROR(-20015, 'Salaire responsable superieur ou egal a celui du chef');
    EXCEPTION WHEN NO_DATA_FOUND THEN NULL;
    END;
END;
/
SHOW ERRORS TRIGGER trg_sal_service

CREATE OR REPLACE TRIGGER trg_sal_projet
AFTER INSERT OR UPDATE OF resp ON projet
DECLARE v_invalide employe%ROWTYPE;
BEGIN
    BEGIN
        SELECT r.* INTO v_invalide FROM employe r JOIN projet p ON p.resp=r.nuempl
        WHERE EXISTS (SELECT 1 FROM service s JOIN employe ch ON ch.nuempl=s.chef WHERE r.salaire>=ch.salaire) AND ROWNUM<=1;
        RAISE_APPLICATION_ERROR(-20015, 'Salaire responsable superieur ou egal a celui du chef');
    EXCEPTION WHEN NO_DATA_FOUND THEN NULL;
    END;
END;
/
SHOW ERRORS TRIGGER trg_sal_projet

-- EX4 : journal des embauches et augmentations au-dessus de 5000 euros.
-- La table EMPLOYE_ALERTE doit exister, sans PK sur NUEMPL si plusieurs
-- alertes historiques pour un même employé sont attendues.
CREATE OR REPLACE TRIGGER trg_alerte_salaire
AFTER INSERT OR UPDATE OF salaire ON employe
FOR EACH ROW
BEGIN
    IF :NEW.salaire > 5000 AND (INSERTING OR :NEW.salaire > :OLD.salaire) THEN
        INSERT INTO employe_alerte(nuempl,nomempl,hebdo,salaire,affect)
        VALUES(:NEW.nuempl,:NEW.nomempl,:NEW.hebdo,:NEW.salaire,:NEW.affect);
    END IF;
END;
/
SHOW ERRORS TRIGGER trg_alerte_salaire
-- Tableau de synthèse réel des triggers compilés :
SELECT trigger_name,trigger_type,triggering_event,table_name,status
FROM user_triggers WHERE trigger_name LIKE 'TRG_%' ORDER BY trigger_name;
/* Tests TD2 (jeu initial facultatif ci-dessus ; exécuter un par un).
UPDATE employe SET salaire=2900 WHERE nuempl=11; -- -20001
UPDATE employe SET hebdo=30 WHERE nuempl=12; ROLLBACK; -- OK
UPDATE employe SET hebdo=30 WHERE nuempl=12;
UPDATE employe SET hebdo=35 WHERE nuempl=12; -- -20002 ; ROLLBACK ensuite
ROLLBACK;
UPDATE employe SET hebdo=9 WHERE nuempl=11; -- -20011
UPDATE travail SET duree=36 WHERE nuempl=11 AND nuproj=101; -- -20011
INSERT INTO projet VALUES(102,'Beta',11);
INSERT INTO travail VALUES(11,102,1);
INSERT INTO projet VALUES(103,'Gamma',11);
INSERT INTO travail VALUES(11,103,1);
INSERT INTO projet VALUES(104,'Delta',11); -- -20012
ROLLBACK;
INSERT INTO projet VALUES(102,'Beta',12);
INSERT INTO projet VALUES(103,'Gamma',12);
INSERT INTO projet VALUES(104,'Delta',12);
INSERT INTO concerne VALUES(1,102);
INSERT INTO concerne VALUES(1,103);
INSERT INTO concerne VALUES(1,104); -- -20013
ROLLBACK;
UPDATE employe SET salaire=6000 WHERE nuempl=12; -- -20014
-- E seul : utiliser un deuxième service dont le chef gagne moins que
-- le responsable d'un autre service, tout en respectant D.
INSERT INTO service VALUES(2,'Second',20);
INSERT INTO employe VALUES(20,'Chef2',35,2800,2); -- -20015 (Alice 3000)
ROLLBACK;
UPDATE employe SET salaire=6500 WHERE nuempl=10;
SELECT * FROM employe_alerte WHERE nuempl=10; -- alerte attendue
ROLLBACK;
DELETE FROM employe WHERE nuempl=12;
SELECT * FROM travail WHERE nuempl=12; -- vide
ROLLBACK;
DELETE FROM projet WHERE nuproj=101;
SELECT * FROM travail WHERE nuproj=101; -- vide
SELECT * FROM concerne WHERE nuproj=101; -- vide
ROLLBACK;
DELETE FROM employe WHERE nuempl=10; -- FK chef : échec immédiat ou COMMIT
ROLLBACK;
*/
-- =====================================================================
-- TD3 EX1/2 - PACKAGE MAJ : SPECIFICATION PUIS BODY
-- IN = entrée ; OUT = sortie ; IN OUT = les deux. IS introduit les
-- déclarations locales (pas DECLARE dans une procédure nommée).
-- Une procédure = un service transactionnel selon le cours.
-- COMMIT valide les changements ; ROLLBACK annule toute la transaction.
-- SET CONSTRAINTS ALL IMMEDIATE avant COMMIT force la vérification des FK
-- différées pour obtenir un diagnostic plus précis. Appeler avec une
-- transaction propre ; ne pas mélanger ces appels et des DML non validés.
-- SQL%NOTFOUND après UPDATE/DELETE : vrai si aucune ligne modifiée.
-- SQL%ROWCOUNT est un nombre : IF SQL%ROWCOUNT = 0 THEN ... END IF;
-- Capturer SQLCODE et SQLERRM avant ROLLBACK. WHEN OTHERS toujours dernier.
-- Les numéros ci-dessous sont proposés : les XX du sujet ne sont pas fixés.

CREATE OR REPLACE PACKAGE maj IS
    PROCEDURE creer_employe(p_id IN NUMBER, p_nom IN VARCHAR2, p_hebdo IN NUMBER, p_salaire IN NUMBER, p_service IN NUMBER);
    PROCEDURE modif_duree(p_id IN NUMBER, p_hebdo IN NUMBER);
    PROCEDURE modif_salaire(p_id IN NUMBER, p_salaire IN NUMBER);
    PROCEDURE ajout_projet(p_id IN NUMBER, p_nom IN VARCHAR2, p_resp IN NUMBER, p_duree IN NUMBER);
    PROCEDURE modif_duree_travail(p_empl IN NUMBER, p_proj IN NUMBER, p_duree IN NUMBER);
    PROCEDURE ajout_travail(p_empl IN NUMBER, p_proj IN NUMBER, p_duree IN NUMBER);
    PROCEDURE ajout_service(p_id IN NUMBER, p_nom IN VARCHAR2, p_chef IN NUMBER, p_nom_chef IN VARCHAR2, p_hebdo IN NUMBER, p_salaire IN NUMBER);
    PROCEDURE supprimer_projet(p_id IN NUMBER);
    PROCEDURE supprimer_employe(p_id IN NUMBER);
END maj;
/
SHOW ERRORS PACKAGE maj

CREATE OR REPLACE PACKAGE BODY maj IS

    -- CREER_EMPLOYE : tableau des correspondances Oracle -> application
    -- -1 -> -20101 : Employe deja existant
    -- -2291 -> -20102 : Service inexistant
    -- -2290 -> -20103 : Duree hebdomadaire invalide ou autre CHECK
    -- -1438 -> -20104 : Nombre trop grand
    -- -12899 -> -20105 : Chaine trop longue
    -- -20014 -> -20106 : Salaire incompatible avec le chef
    -- -20015 -> -20107 : Salaire incompatible avec un responsable
    -- -20999 : autres erreurs (diagnostic Oracle conservé).
    PROCEDURE creer_employe(p_id IN NUMBER, p_nom IN VARCHAR2, p_hebdo IN NUMBER, p_salaire IN NUMBER, p_service IN NUMBER) IS
        v_code NUMBER;
        v_msg VARCHAR2(4000);
        e_absent EXCEPTION;
    BEGIN
        INSERT INTO employe(nuempl,nomempl,hebdo,salaire,affect) VALUES(p_id,p_nom,p_hebdo,p_salaire,p_service);
        SET CONSTRAINTS ALL IMMEDIATE;
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE;
            v_msg := SQLERRM;
            ROLLBACK;
            CASE v_code
                WHEN -1 THEN RAISE_APPLICATION_ERROR(-20101, 'Employe deja existant');
                WHEN -2291 THEN RAISE_APPLICATION_ERROR(-20102, 'Service inexistant');
                WHEN -2290 THEN RAISE_APPLICATION_ERROR(-20103, 'Duree hebdomadaire invalide ou autre CHECK');
                WHEN -1438 THEN RAISE_APPLICATION_ERROR(-20104, 'Nombre trop grand');
                WHEN -12899 THEN RAISE_APPLICATION_ERROR(-20105, 'Chaine trop longue');
                WHEN -20014 THEN RAISE_APPLICATION_ERROR(-20106, 'Salaire incompatible avec le chef');
                WHEN -20015 THEN RAISE_APPLICATION_ERROR(-20107, 'Salaire incompatible avec un responsable');
                ELSE RAISE_APPLICATION_ERROR(-20999, 'Erreur inattendue : ' || SUBSTR(v_msg,1,400));
            END CASE;
    END creer_employe;

    -- MODIF_DUREE : tableau des correspondances Oracle -> application
    -- Aucune ligne -> -20701
    -- -20011 -> -20702 : Hebdo inferieure au total travail
    -- -20002 -> -20703 : Augmentation hebdo interdite
    -- -2290 -> -20704 : Hebdo invalide
    -- -1438 -> -20705 : Nombre trop grand
    -- -20999 : autres erreurs (diagnostic Oracle conservé).
    PROCEDURE modif_duree(p_id IN NUMBER, p_hebdo IN NUMBER) IS
        v_code NUMBER;
        v_msg VARCHAR2(4000);
        e_absent EXCEPTION;
    BEGIN
        UPDATE employe SET hebdo=p_hebdo WHERE nuempl=p_id;
        IF SQL%NOTFOUND THEN RAISE e_absent; END IF;
        SET CONSTRAINTS ALL IMMEDIATE;
        COMMIT;
    EXCEPTION
        WHEN e_absent THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20701, 'Enregistrement inexistant');
        WHEN OTHERS THEN
            v_code := SQLCODE;
            v_msg := SQLERRM;
            ROLLBACK;
            CASE v_code
                WHEN -20011 THEN RAISE_APPLICATION_ERROR(-20702, 'Hebdo inferieure au total travail');
                WHEN -20002 THEN RAISE_APPLICATION_ERROR(-20703, 'Augmentation hebdo interdite');
                WHEN -2290 THEN RAISE_APPLICATION_ERROR(-20704, 'Hebdo invalide');
                WHEN -1438 THEN RAISE_APPLICATION_ERROR(-20705, 'Nombre trop grand');
                ELSE RAISE_APPLICATION_ERROR(-20999, 'Erreur inattendue : ' || SUBSTR(v_msg,1,400));
            END CASE;
    END modif_duree;

    -- MODIF_SALAIRE : tableau des correspondances Oracle -> application
    -- Aucune ligne -> -20201
    -- -20001 -> -20202 : Baisse salaire interdite
    -- -20014 -> -20203 : Regle salaire chef/employe
    -- -20015 -> -20204 : Regle salaire chef/responsable
    -- -2290 -> -20205 : Salaire invalide
    -- -1438 -> -20206 : Nombre trop grand
    -- -20999 : autres erreurs (diagnostic Oracle conservé).
    PROCEDURE modif_salaire(p_id IN NUMBER, p_salaire IN NUMBER) IS
        v_code NUMBER;
        v_msg VARCHAR2(4000);
        e_absent EXCEPTION;
    BEGIN
        UPDATE employe SET salaire=p_salaire WHERE nuempl=p_id;
        IF SQL%ROWCOUNT=0 THEN RAISE e_absent; END IF;
        SET CONSTRAINTS ALL IMMEDIATE;
        COMMIT;
    EXCEPTION
        WHEN e_absent THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20201, 'Enregistrement inexistant');
        WHEN OTHERS THEN
            v_code := SQLCODE;
            v_msg := SQLERRM;
            ROLLBACK;
            CASE v_code
                WHEN -20001 THEN RAISE_APPLICATION_ERROR(-20202, 'Baisse salaire interdite');
                WHEN -20014 THEN RAISE_APPLICATION_ERROR(-20203, 'Regle salaire chef/employe');
                WHEN -20015 THEN RAISE_APPLICATION_ERROR(-20204, 'Regle salaire chef/responsable');
                WHEN -2290 THEN RAISE_APPLICATION_ERROR(-20205, 'Salaire invalide');
                WHEN -1438 THEN RAISE_APPLICATION_ERROR(-20206, 'Nombre trop grand');
                ELSE RAISE_APPLICATION_ERROR(-20999, 'Erreur inattendue : ' || SUBSTR(v_msg,1,400));
            END CASE;
    END modif_salaire;

    -- AJOUT_PROJET : tableau des correspondances Oracle -> application
    -- -1 -> -20301 : Projet ou travail deja existant
    -- -2291 -> -20302 : Responsable inexistant ou reference invalide
    -- -20012 -> -20303 : Responsable a deja trois projets
    -- -20011 -> -20304 : Total heures depasse hebdo
    -- -20015 -> -20305 : Salaire responsable invalide
    -- -2290 -> -20306 : Duree invalide
    -- -1438 -> -20307 : Nombre trop grand
    -- -12899 -> -20308 : Nom trop long
    -- -20999 : autres erreurs (diagnostic Oracle conservé).
    PROCEDURE ajout_projet(p_id IN NUMBER, p_nom IN VARCHAR2, p_resp IN NUMBER, p_duree IN NUMBER) IS
        v_code NUMBER;
        v_msg VARCHAR2(4000);
        e_absent EXCEPTION;
    BEGIN
        INSERT INTO projet(nuproj,nomproj,resp) VALUES(p_id,p_nom,p_resp);
        INSERT INTO travail(nuempl,nuproj,duree) VALUES(p_resp,p_id,p_duree);
        SET CONSTRAINTS ALL IMMEDIATE;
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE;
            v_msg := SQLERRM;
            ROLLBACK;
            CASE v_code
                WHEN -1 THEN RAISE_APPLICATION_ERROR(-20301, 'Projet ou travail deja existant');
                WHEN -2291 THEN RAISE_APPLICATION_ERROR(-20302, 'Responsable inexistant ou reference invalide');
                WHEN -20012 THEN RAISE_APPLICATION_ERROR(-20303, 'Responsable a deja trois projets');
                WHEN -20011 THEN RAISE_APPLICATION_ERROR(-20304, 'Total heures depasse hebdo');
                WHEN -20015 THEN RAISE_APPLICATION_ERROR(-20305, 'Salaire responsable invalide');
                WHEN -2290 THEN RAISE_APPLICATION_ERROR(-20306, 'Duree invalide');
                WHEN -1438 THEN RAISE_APPLICATION_ERROR(-20307, 'Nombre trop grand');
                WHEN -12899 THEN RAISE_APPLICATION_ERROR(-20308, 'Nom trop long');
                ELSE RAISE_APPLICATION_ERROR(-20999, 'Erreur inattendue : ' || SUBSTR(v_msg,1,400));
            END CASE;
    END ajout_projet;

    -- MODIF_DUREE_TRAVAIL : tableau des correspondances Oracle -> application
    -- Aucune ligne -> -20401
    -- -20011 -> -20402 : Total heures depasse hebdo
    -- -2290 -> -20403 : Duree invalide
    -- -1438 -> -20404 : Nombre trop grand
    -- -20999 : autres erreurs (diagnostic Oracle conservé).
    PROCEDURE modif_duree_travail(p_empl IN NUMBER, p_proj IN NUMBER, p_duree IN NUMBER) IS
        v_code NUMBER;
        v_msg VARCHAR2(4000);
        e_absent EXCEPTION;
    BEGIN
        UPDATE travail SET duree=p_duree WHERE nuempl=p_empl AND nuproj=p_proj;
        IF SQL%NOTFOUND THEN RAISE e_absent; END IF;
        SET CONSTRAINTS ALL IMMEDIATE;
        COMMIT;
    EXCEPTION
        WHEN e_absent THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20401, 'Enregistrement inexistant');
        WHEN OTHERS THEN
            v_code := SQLCODE;
            v_msg := SQLERRM;
            ROLLBACK;
            CASE v_code
                WHEN -20011 THEN RAISE_APPLICATION_ERROR(-20402, 'Total heures depasse hebdo');
                WHEN -2290 THEN RAISE_APPLICATION_ERROR(-20403, 'Duree invalide');
                WHEN -1438 THEN RAISE_APPLICATION_ERROR(-20404, 'Nombre trop grand');
                ELSE RAISE_APPLICATION_ERROR(-20999, 'Erreur inattendue : ' || SUBSTR(v_msg,1,400));
            END CASE;
    END modif_duree_travail;

    -- AJOUT_TRAVAIL : tableau des correspondances Oracle -> application
    -- -1 -> -20501 : Travail deja existant
    -- -2291 -> -20502 : Employe ou projet inexistant
    -- -20011 -> -20503 : Total heures depasse hebdo
    -- -2290 -> -20504 : Duree invalide
    -- -1438 -> -20505 : Nombre trop grand
    -- -20999 : autres erreurs (diagnostic Oracle conservé).
    PROCEDURE ajout_travail(p_empl IN NUMBER, p_proj IN NUMBER, p_duree IN NUMBER) IS
        v_code NUMBER;
        v_msg VARCHAR2(4000);
        e_absent EXCEPTION;
    BEGIN
        INSERT INTO travail(nuempl,nuproj,duree) VALUES(p_empl,p_proj,p_duree);
        SET CONSTRAINTS ALL IMMEDIATE;
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE;
            v_msg := SQLERRM;
            ROLLBACK;
            CASE v_code
                WHEN -1 THEN RAISE_APPLICATION_ERROR(-20501, 'Travail deja existant');
                WHEN -2291 THEN RAISE_APPLICATION_ERROR(-20502, 'Employe ou projet inexistant');
                WHEN -20011 THEN RAISE_APPLICATION_ERROR(-20503, 'Total heures depasse hebdo');
                WHEN -2290 THEN RAISE_APPLICATION_ERROR(-20504, 'Duree invalide');
                WHEN -1438 THEN RAISE_APPLICATION_ERROR(-20505, 'Nombre trop grand');
                ELSE RAISE_APPLICATION_ERROR(-20999, 'Erreur inattendue : ' || SUBSTR(v_msg,1,400));
            END CASE;
    END ajout_travail;

    -- AJOUT_SERVICE : tableau des correspondances Oracle -> application
    -- -1 -> -20801 : Service ou employe deja existant
    -- -2291 -> -20802 : Reference chef/service invalide
    -- -2292 -> -20803 : Chef deja lie a un autre service
    -- -20014 -> -20804 : Regle salaire chef/employe
    -- -20015 -> -20805 : Regle salaire chef/responsable
    -- -2290 -> -20806 : Valeur CHECK invalide
    -- -1438 -> -20807 : Nombre trop grand
    -- -12899 -> -20808 : Chaine trop longue
    -- -20999 : autres erreurs (diagnostic Oracle conservé).
    PROCEDURE ajout_service(p_id IN NUMBER, p_nom IN VARCHAR2, p_chef IN NUMBER, p_nom_chef IN VARCHAR2, p_hebdo IN NUMBER, p_salaire IN NUMBER) IS
        v_code NUMBER;
        v_msg VARCHAR2(4000);
        e_absent EXCEPTION;
    BEGIN
        INSERT INTO service(nuserv,nomserv,chef) VALUES(p_id,p_nom,p_chef);
        UPDATE employe SET affect=p_id WHERE nuempl=p_chef;
        IF SQL%NOTFOUND THEN
            INSERT INTO employe(nuempl,nomempl,hebdo,salaire,affect) VALUES(p_chef,p_nom_chef,p_hebdo,p_salaire,p_id);
        END IF;
        SET CONSTRAINTS ALL IMMEDIATE;
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE;
            v_msg := SQLERRM;
            ROLLBACK;
            CASE v_code
                WHEN -1 THEN RAISE_APPLICATION_ERROR(-20801, 'Service ou employe deja existant');
                WHEN -2291 THEN RAISE_APPLICATION_ERROR(-20802, 'Reference chef/service invalide');
                WHEN -2292 THEN RAISE_APPLICATION_ERROR(-20803, 'Chef deja lie a un autre service');
                WHEN -20014 THEN RAISE_APPLICATION_ERROR(-20804, 'Regle salaire chef/employe');
                WHEN -20015 THEN RAISE_APPLICATION_ERROR(-20805, 'Regle salaire chef/responsable');
                WHEN -2290 THEN RAISE_APPLICATION_ERROR(-20806, 'Valeur CHECK invalide');
                WHEN -1438 THEN RAISE_APPLICATION_ERROR(-20807, 'Nombre trop grand');
                WHEN -12899 THEN RAISE_APPLICATION_ERROR(-20808, 'Chaine trop longue');
                ELSE RAISE_APPLICATION_ERROR(-20999, 'Erreur inattendue : ' || SUBSTR(v_msg,1,400));
            END CASE;
    END ajout_service;

    -- SUPPRIMER_PROJET : tableau des correspondances Oracle -> application
    -- Aucune ligne -> -20601
    -- -2292 -> -20602 : Projet encore reference
    -- -20999 : autres erreurs (diagnostic Oracle conservé).
    PROCEDURE supprimer_projet(p_id IN NUMBER) IS
        v_code NUMBER;
        v_msg VARCHAR2(4000);
        e_absent EXCEPTION;
    BEGIN
        DELETE FROM projet WHERE nuproj=p_id;
        IF SQL%NOTFOUND THEN RAISE e_absent; END IF;
        SET CONSTRAINTS ALL IMMEDIATE;
        COMMIT;
    EXCEPTION
        WHEN e_absent THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20601, 'Enregistrement inexistant');
        WHEN OTHERS THEN
            v_code := SQLCODE;
            v_msg := SQLERRM;
            ROLLBACK;
            CASE v_code
                WHEN -2292 THEN RAISE_APPLICATION_ERROR(-20602, 'Projet encore reference');
                ELSE RAISE_APPLICATION_ERROR(-20999, 'Erreur inattendue : ' || SUBSTR(v_msg,1,400));
            END CASE;
    END supprimer_projet;

    -- SUPPRIMER_EMPLOYE : tableau des correspondances Oracle -> application
    -- Aucune ligne -> -20611
    -- -2292 -> -20612 : Employe chef ou responsable encore reference
    -- -2291 -> -20612 : Employe chef ou responsable encore reference
    -- -20999 : autres erreurs (diagnostic Oracle conservé).
    PROCEDURE supprimer_employe(p_id IN NUMBER) IS
        v_code NUMBER;
        v_msg VARCHAR2(4000);
        e_absent EXCEPTION;
    BEGIN
        DELETE FROM employe WHERE nuempl=p_id;
        IF SQL%NOTFOUND THEN RAISE e_absent; END IF;
        SET CONSTRAINTS ALL IMMEDIATE;
        COMMIT;
    EXCEPTION
        WHEN e_absent THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20611, 'Enregistrement inexistant');
        WHEN OTHERS THEN
            v_code := SQLCODE;
            v_msg := SQLERRM;
            ROLLBACK;
            CASE v_code
                WHEN -2292 THEN RAISE_APPLICATION_ERROR(-20612, 'Employe chef ou responsable encore reference');
                WHEN -2291 THEN RAISE_APPLICATION_ERROR(-20612, 'Employe chef ou responsable encore reference');
                ELSE RAISE_APPLICATION_ERROR(-20999, 'Erreur inattendue : ' || SUBSTR(v_msg,1,400));
            END CASE;
    END supprimer_employe;
END maj;
/
SHOW ERRORS PACKAGE BODY maj

-- TD3 EX3 : LECTURE. Un REF CURSOR transporte un résultat multi-lignes.
-- On garde les trois versions a/b/c sous des noms distincts pour réviser.
-- La version finale demandée est LISTE_EMPLOYES. LEFT JOIN conserve les
-- employés sans service trouvé ; NVL transforme SUM(NULL) en 0.
CREATE OR REPLACE PACKAGE lecture IS
    TYPE cur_empl IS REF CURSOR;
    PROCEDURE liste_employes_a(liste OUT cur_empl);
    PROCEDURE liste_employes_b(liste OUT cur_empl);
    PROCEDURE liste_employes(liste OUT cur_empl);
    PROCEDURE projets_employe(p_empl IN NUMBER, liste OUT cur_empl);
    PROCEDURE projets_service(p_serv IN NUMBER, liste OUT cur_empl);
END lecture;
/
SHOW ERRORS PACKAGE lecture
CREATE OR REPLACE PACKAGE BODY lecture IS
    PROCEDURE liste_employes_a(liste OUT cur_empl) IS
    BEGIN OPEN liste FOR SELECT * FROM employe; END;
    PROCEDURE liste_employes_b(liste OUT cur_empl) IS
    BEGIN
        OPEN liste FOR SELECT e.*,s.nomserv FROM employe e
        LEFT JOIN service s ON s.nuserv=e.affect;
    END;
    PROCEDURE liste_employes(liste OUT cur_empl) IS
    BEGIN
        OPEN liste FOR SELECT e.*,s.nomserv,
            NVL((SELECT SUM(t.duree) FROM travail t WHERE t.nuempl=e.nuempl),0) AS total_heures
        FROM employe e LEFT JOIN service s ON s.nuserv=e.affect;
    END;
    PROCEDURE projets_employe(p_empl IN NUMBER, liste OUT cur_empl) IS
    BEGIN
        OPEN liste FOR SELECT e.nomempl,p.nomproj,t.duree
        FROM travail t JOIN employe e ON e.nuempl=t.nuempl
        JOIN projet p ON p.nuproj=t.nuproj WHERE t.nuempl=p_empl;
    END;
    PROCEDURE projets_service(p_serv IN NUMBER, liste OUT cur_empl) IS
    BEGIN
        OPEN liste FOR SELECT p.* FROM projet p JOIN concerne c ON c.nuproj=p.nuproj
        WHERE c.nuserv=p_serv;
    END;
END lecture;
/
SHOW ERRORS PACKAGE BODY lecture
-- Tests de lecture non destructifs (F5) :
VARIABLE li REFCURSOR
EXEC lecture.liste_employes_a(:li)
PRINT li
EXEC lecture.liste_employes_b(:li)
PRINT li
EXEC lecture.liste_employes(:li)
PRINT li
EXEC lecture.projets_employe(11,:li)
PRINT li
EXEC lecture.projets_service(1,:li)
PRINT li
/* Tests MAJ : indépendants sauf indication contraire ; jeu initial requis.
   ATTENTION : MAJ fait COMMIT, un ROLLBACK externe ne défait pas un succès.
   Les erreurs attendues supposent le schéma de démonstration.
EXEC maj.creer_employe(11,'Doublon',35,1000,1) -- -20101
EXEC maj.creer_employe(30,'Inconnu',35,1000,999) -- -20102
EXEC maj.creer_employe(30,'Test',36,1000,1) -- -20103
EXEC maj.creer_employe(10000,'Test',35,1000,1) -- -20104
EXEC maj.creer_employe(30,RPAD('X',51,'X'),35,1000,1) -- -20105
EXEC maj.creer_employe(30,'Test',35,7000,1) -- -20106
EXEC maj.modif_duree(999,20) -- -20701
EXEC maj.modif_duree(11,5) -- -20702
EXEC maj.modif_salaire(999,5000) -- -20201
EXEC maj.modif_salaire(11,1000) -- -20202
EXEC maj.ajout_projet(101,'Doublon',11,1) -- -20301
EXEC maj.ajout_projet(110,'Trop heures',11,30) -- -20304 ; vérifier absence 110
SELECT * FROM projet WHERE nuproj=110;
EXEC maj.modif_duree_travail(999,101,1) -- -20401
EXEC maj.modif_duree_travail(11,101,36) -- -20402
EXEC maj.ajout_travail(11,101,1) -- -20501
EXEC maj.ajout_travail(999,101,1) -- -20502
EXEC maj.ajout_service(1,'Doublon',10,'Chef',35,6000) -- -20801
EXEC maj.supprimer_projet(999) -- -20601
-- Cas de succès (à effectuer en dernier, car validés définitivement) :
EXEC maj.creer_employe(30,'Test',35,2000,1)
EXEC maj.ajout_projet(110,'Nouveau',30,5)
EXEC maj.modif_duree_travail(30,110,6)
EXEC maj.ajout_travail(12,110,2)
EXEC maj.modif_duree(30,30)
EXEC maj.modif_salaire(30,2100)
EXEC maj.supprimer_projet(110)
EXEC maj.supprimer_employe(30)
EXEC maj.ajout_service(2,'Test service',20,'Chef2',35,6500)
*/
-- =====================================================================
-- TD4 JDBC : les commandes SQL équivalentes et le code Kotlin sont dans
-- le commentaire ci-dessous. SQL Developer ne compile pas le Kotlin.
-- Le TD saute la question 7 : la numérotation est conservée.

/* TD4 Q1-Q5 : IntelliJ, projet Kotlin sans Gradle selon le sujet.
 Ajouter les JAR JDBC Oracle fournis sur Madoc dans Module Dependencies.
 Créer les packages BD, Bean, DAO, Application. URL JDBC fournie par IUT.
 Ne jamais inscrire un vrai mot de passe dans le dépôt Git.

 // BD/SessionOracle.kt
 package BD
 import java.sql.DriverManager
 import java.sql.Connection
 class SessionOracle(url: String, login: String, password: String): AutoCloseable {
     val connexion: Connection = DriverManager.getConnection(url,login,password)
     override fun close() = connexion.close()
 }
 // Bean/Projet.kt
 package Bean
 data class Projet(val nuproj:Int,val nomproj:String,val resp:Int)
 // Bean/Travail.kt
 package Bean
 data class Travail(val nuempl:Int,val nuproj:Int,val duree:Int)

 // DAO/DAOProjet.kt : Q5 Statement (interpolation, demandée mais risquée).
 package DAO
 import BD.SessionOracle
 import Bean.Projet
 import Bean.Travail
 import java.sql.Connection
 open class DAOProjet(val session:SessionOracle) {
     protected val c:Connection get()=session.connexion
     protected fun transaction(action:()->Unit) {
         val ancien=c.autoCommit
         c.autoCommit=false
         try { action(); c.commit() }
         catch(e:Exception) { c.rollback(); throw e }
         finally { c.autoCommit=ancien }
     }
     open fun create(p:Projet,tr:Travail) = transaction {
         require(p.nuproj==tr.nuproj && p.resp==tr.nuempl)
         c.createStatement().use { st ->
             // Doublement des apostrophes, mais préférer PreparedStatement.
             val nom=p.nomproj.replace("'","''")
             st.executeUpdate("INSERT INTO projet VALUES(${p.nuproj}, '$nom', ${p.resp})")
             st.executeUpdate("INSERT INTO travail VALUES(${tr.nuempl},${tr.nuproj},${tr.duree})")
         }
     }
     open fun update(p:Projet) = transaction {
         c.createStatement().use { st ->
             val nom=p.nomproj.replace("'","''")
             check(st.executeUpdate("UPDATE projet SET nomproj='$nom',resp=${p.resp} WHERE nuproj=${p.nuproj}")>0)
         }
     }
     open fun delete(p:Projet) = transaction {
         c.createStatement().use { st ->
             check(st.executeUpdate("DELETE FROM projet WHERE nuproj=${p.nuproj}")>0)
         }
     }
     fun read():List<Projet> {
         val resultat=mutableListOf<Projet>()
         c.createStatement().use { st ->
             st.executeQuery("SELECT * FROM projet").use { rs ->
                 while(rs.next()) resultat.add(Projet(rs.getInt("nuproj"),rs.getString("nomproj"),rs.getInt("resp")))
             }
         }
         return resultat
     }
 }
 // Q8 : DAO/DAOProjetBis.kt. Les ? sont numérotés à partir de 1.
 // executeUpdate() renvoie le nombre de lignes ; executeQuery() un ResultSet.
 package DAO
 import BD.SessionOracle
 import Bean.Projet
 import Bean.Travail
 class DAOProjetBis(s:SessionOracle):DAOProjet(s) {
     override fun create(p:Projet,tr:Travail) = transaction {
         require(p.nuproj==tr.nuproj && p.resp==tr.nuempl)
         c.prepareStatement("INSERT INTO projet VALUES(?,?,?)").use { st ->
             st.setInt(1,p.nuproj); st.setString(2,p.nomproj); st.setInt(3,p.resp); st.executeUpdate()
         }
         c.prepareStatement("INSERT INTO travail VALUES(?,?,?)").use { st ->
             st.setInt(1,tr.nuempl); st.setInt(2,tr.nuproj); st.setInt(3,tr.duree); st.executeUpdate()
         }
     }
     override fun update(p:Projet) = transaction {
         c.prepareStatement("UPDATE projet SET nomproj=?,resp=? WHERE nuproj=?").use { st ->
             st.setString(1,p.nomproj); st.setInt(2,p.resp); st.setInt(3,p.nuproj); check(st.executeUpdate()>0)
         }
     }
     override fun delete(p:Projet) = transaction {
         c.prepareStatement("DELETE FROM projet WHERE nuproj=?").use { st ->
             st.setInt(1,p.nuproj); check(st.executeUpdate()>0)
         }
     }
 }
 // Q9 : DAO/DAOMAJ.kt. Le package SQL gère COMMIT/ROLLBACK.
 package DAO
 import BD.SessionOracle
 import Bean.Projet
 import Bean.Travail
 class DAOMAJ(private val s:SessionOracle) {
     fun ajoutProjet(p:Projet,t:Travail) {
         require(p.nuproj==t.nuproj && p.resp==t.nuempl)
         s.connexion.prepareCall("{call MAJ.AJOUT_PROJET(?,?,?,?)}").use { st ->
             st.setInt(1,p.nuproj); st.setString(2,p.nomproj); st.setInt(3,p.resp); st.setInt(4,t.duree); st.execute()
         }
     }
     fun modifDuree(t:Travail) {
         s.connexion.prepareCall("{call MAJ.MODIF_DUREE_TRAVAIL(?,?,?)}").use { st ->
             st.setInt(1,t.nuempl); st.setInt(2,t.nuproj); st.setInt(3,t.duree); st.execute()
         }
     }
     fun ajoutTravail(t:Travail) {
         s.connexion.prepareCall("{call MAJ.AJOUT_TRAVAIL(?,?,?)}").use { st ->
             st.setInt(1,t.nuempl); st.setInt(2,t.nuproj); st.setInt(3,t.duree); st.execute()
         }
     }
 }
 // Q10 : DAO/DAOLecture.kt. Types.REF_CURSOR nécessite un pilote compatible
 // JDBC 4.2 ; avec certains anciens pilotes utiliser OracleTypes.CURSOR.
 package DAO
 import BD.SessionOracle
 import java.sql.Types
 import java.sql.ResultSet
 class DAOLecture(private val s:SessionOracle) {
     private fun lire(sql:String,id:Int?=null):List<List<Any?>> {
         val lignes=mutableListOf<List<Any?>>()
         s.connexion.prepareCall(sql).use { st ->
             val pos=if(id==null) 1 else 2
             if(id!=null) st.setInt(1,id)
             st.registerOutParameter(pos,Types.REF_CURSOR)
             st.execute()
             (st.getObject(pos) as ResultSet).use { rs ->
                 while(rs.next()) lignes.add((1..rs.metaData.columnCount).map { rs.getObject(it) })
             }
         }
         return lignes
     }
     fun employes()=lire("{call LECTURE.LISTE_EMPLOYES(?)}")
     fun projetsEmploye(id:Int)=lire("{call LECTURE.PROJETS_EMPLOYE(?,?)}",id)
     fun projetsService(id:Int)=lire("{call LECTURE.PROJETS_SERVICE(?,?)}",id)
 }
 // Q3/Q6 : Application/Main.kt. Définir les variables d'environnement.
 package Application
 import BD.SessionOracle
 import Bean.Projet
 import Bean.Travail
 import DAO.*
 fun main() {
     SessionOracle(System.getenv("ORACLE_URL"),System.getenv("ORACLE_USER"),System.getenv("ORACLE_PASSWORD")).use { s ->
         val dao=DAOProjetBis(s) // remplacer par DAOProjet pour tester Statement
         val p=Projet(120,"Test JDBC",11)
         val t=Travail(11,120,1)
         println(dao.read()); dao.create(p,t); println(dao.read())
         dao.update(p.copy(nomproj="Test modifie")); println(dao.read())
         dao.delete(p); println(dao.read())
         println(DAOLecture(s).employes())
         // MAJ (jeu de démonstration seulement) :
         // DAOMAJ(s).ajoutProjet(p,t)
         // DAOMAJ(s).modifDuree(t.copy(duree=2))
         // DAOMAJ(s).ajoutTravail(Travail(12,120,1))
     }
 }
 -- Correspondance SQL Developer : les requêtes avec ? ne sont pas du SQL
 -- autonome ; remplacer par des valeurs ou utiliser les binds :nom.
 -- Exemple SQL : SELECT * FROM projet;
 -- Exemple appel : EXEC maj.ajout_projet(120,'Test JDBC',11,1)
 -- Pour SQLException en Kotlin : e.errorCode (positif avec Oracle JDBC),
 -- e.message. Ne pas confondre avec SQLCODE négatif en PL/SQL.
 -- Les classes sont des propositions : fichiers Madoc non fournis.
*/
-- =====================================================================
-- FICHE EXPRESS : BLOCS PL/SQL, CURSEURS, COLLECTIONS ET TRANSACTIONS
-- =====================================================================
DECLARE
    v_nom employe.nomempl%TYPE;
    v_total NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_total FROM employe;
    DBMS_OUTPUT.PUT_LINE('Nombre employes : ' || v_total);
    -- SELECT INTO scalaire doit rendre exactement une ligne.
    SELECT nomempl INTO v_nom FROM employe WHERE nuempl=11;
    DBMS_OUTPUT.PUT_LINE(v_nom);
EXCEPTION
    WHEN NO_DATA_FOUND THEN DBMS_OUTPUT.PUT_LINE('Employe absent');
    WHEN TOO_MANY_ROWS THEN DBMS_OUTPUT.PUT_LINE('Plusieurs lignes');
END;
/
-- Curseur explicite : OPEN, FETCH, EXIT WHEN, traitement, CLOSE.
DECLARE
    CURSOR c IS SELECT * FROM employe;
    v employe%ROWTYPE;
BEGIN
    OPEN c;
    LOOP
        FETCH c INTO v;
        EXIT WHEN c%NOTFOUND;
        DBMS_OUTPUT.PUT_LINE(v.nomempl);
    END LOOP;
    CLOSE c;
END;
/
-- FOR sur curseur : ouverture, lecture et fermeture automatiques.
BEGIN
    FOR v IN (SELECT * FROM projet) LOOP
        DBMS_OUTPUT.PUT_LINE(v.nomproj);
    END LOOP;
END;
/
-- Collection VARRAY et FORALL : envoi groupé de DML, pas un FOR classique.
-- Exemple non destructif, ROLLBACK annule les mises à jour.
/*
DECLARE
    TYPE t_ids IS VARRAY(10) OF NUMBER;
    ids t_ids := t_ids(11,12);
BEGIN
    FORALL i IN 1..ids.COUNT
        UPDATE employe SET hebdo=hebdo WHERE nuempl=ids(i);
    FOR i IN 1..ids.COUNT LOOP
        DBMS_OUTPUT.PUT_LINE(SQL%BULK_ROWCOUNT(i));
    END LOOP;
    ROLLBACK;
END;
/
*/
-- Diagnostic final : zéro erreur attendu, à vérifier sur votre Oracle.
SELECT name,type,line,position,text FROM user_errors
WHERE name IN ('MAJ','LECTURE') OR name LIKE 'TRG_%' ORDER BY name,type,sequence;
-- FIN : aucun test n'a été exécuté sur une instance Oracle lors de la rédaction.

