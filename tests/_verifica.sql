-- =====================================================================
-- Functia folosita de testele automate (ruleaza prima, in containerul de test).
--   SELECT teste.verifica(conditie, 'mesaj');
-- Rezultatele interogarilor nu se afiseaza (psql -o /dev/null); conteaza doar mesajele.
-- Conditie adevarata -> NOTICE 'OK: mesaj'; altfel eroare 'ESUAT: mesaj',
-- iar psql se opreste (ON_ERROR_STOP). Conditia poate contine subinterogari.
-- Schema separata "teste" nu se amesteca printre tabelele cursului (schema public).
-- =====================================================================
CREATE SCHEMA IF NOT EXISTS teste;

CREATE OR REPLACE FUNCTION teste.verifica(conditie boolean, mesaj text)
RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
    IF conditie IS TRUE THEN
        RAISE NOTICE 'OK: %', mesaj;
    ELSE
        RAISE EXCEPTION 'ESUAT: %', mesaj;
    END IF;
END;
$$;
