//package iut.nantes.hibernate.entities.manytomanywithparameter;
//
//import jakarta.persistence.*;
//
//import java.util.*;
//
//@Entity
//@Table(name = "iut.nantes.hibernate.entities.manytomanywithparameter.User")
//public class User {
//
//    @Id
//    @GeneratedValue(strategy = GenerationType.IDENTITY)
//    private Integer id ;
//
//    private String nom ;
//
//    private List<UserProduct> products = new ArrayList<>();
//
//
//    public  User(String nom){
//        this.nom = nom;
//    }
//
//    public void addProduct(Product product , Integer idx){
//        UserProduct userProduct = new UserProduct(this,product,idx);
//        products.add(userProduct);
//    }
//
//    public Integer getId(){
//        return id;
//    }
//
//    public Set<UserProduct> getProducts(){
//        return products;
//    }
//
//
//}
