package DAO

import Bean.*
import Main.BD.SessionOracle
import java.sql.SQLException

class DAOMAJ(private val session: SessionOracle) {


    fun ajoutProjet(p: Projet,duree : Int) {
        println("\najout projet avec CallableStatement")

        try {
            session.conn!!.prepareCall(
                "CALL MAJ.CREE_PROJET(?,?,?,"+ duree+")"
            ).use { statement ->

                statement.setInt(1, p.nuproj)
                statement.setString(2, p.nomproj)
                statement.setInt(3, p.resp)

                statement.execute()

                println("Ajout du projet avec succes")
            }
        }
        catch (e: SQLException) {
            println("Erreur lors de l'ajout du projet")
            println(e)
        }
    }


    fun modifierDuree(tr: Travail) {
        println("\nmodification duree avec CallableStatement")

        try {
            session.conn!!.prepareCall(
                "CALL MAJ.MODIF_DUREE(?,?)"
            ).use { statement ->

                statement.setInt(1, tr.nuempl)
                statement.setInt(2, tr.duree)

                statement.execute()

                println("Modification de la duree avec succes")
            }
        }
        catch (e: SQLException) {
            println("Erreur lors de la modification de la duree")
            println(e)
        }
    }


    fun ajoutTravail(tr: Travail) {
        println("\najout travail avec CallableStatement")

        try {
            session.conn!!.prepareCall(
                "CALL MAJ.CREE_TRAVAIL(?,?,?)"
            ).use { statement ->

                statement.setInt(1, tr.nuempl)
                statement.setInt(2, tr.nuproj)
                statement.setInt(3, tr.duree)

                statement.execute()

                println("Ajout travail avec succes")
            }
        }
        catch (e: SQLException) {
            println("Erreur lors de l'ajout du travail")
            println(e)
        }
    }
}