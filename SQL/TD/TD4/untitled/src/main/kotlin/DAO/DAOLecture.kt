package DAO

import Bean.Employee
import Main.BD.SessionOracle

class DAOLecture(private val session : SessionOracle) {
    fun liste_employe(employe: Employee){
        session.conn!!.createStatement().executeQuery("VARIABLE li REFCURSOR").use { resultSet ->
            resultSet.getString(1)
        }
        session.conn!!.prepareStatement("EXECUTE LECTURE.LISTE_EMPLOYES($employe,)")
    }
}